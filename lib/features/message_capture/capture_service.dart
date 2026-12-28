import 'package:flutter/foundation.dart' show FlutterError, FlutterErrorDetails;

import '../../data/database.dart';
import '../../data/modes_db.dart';
import '../../data/tables.dart';
import 'message_source.dart';
import 'notification_bridge.dart';
import 'notification_message.dart';
import 'parser/bank_message.dart';
import 'parser/bank_templates.dart';
import 'parser/message_parser.dart';

enum _Outcome { rejected, seen, queued, autoFilled }

/// What a scan did. Surfaced to the user so capture is never a black box.
class CaptureResult {
  const CaptureResult({
    this.scanned = 0,
    this.ingested = 0,
    this.autoFilled = 0,
    this.skippedSender = 0,
    this.rejected = 0,
    this.reason,
  });

  final int scanned;
  final int ingested;
  final int autoFilled;
  final int skippedSender;
  final int rejected;

  /// Non-null when nothing ran: disabled, unsupported, or no permission.
  final String? reason;

  bool get didRun => reason == null;
}

/// Scans the message inbox or takes in captured notifications, parses,
/// dedupes, and queues review cards.
///
/// Auto-Approve only ever fires from a **learned merchant rule** with a
/// confident parse and a known account. Never from a fresh guess — a wrong
/// auto-post silently corrupts the ledger.
class CaptureService {
  const CaptureService({
    required this.db,
    required this.source,
    this.parser = const MessageParser(),
  });

  final AppDatabase db;
  final MessageSource source;
  final MessageParser parser;

  /// How far back the very first scan looks.
  static const firstScanWindow = Duration(days: 30);

  Future<CaptureResult> scan() async {
    final settings = await db.getSettings();
    if (!settings.messageCaptureEnabled) {
      return const CaptureResult(reason: 'Message capture is off');
    }
    if (!await source.isSupported()) {
      return const CaptureResult(reason: 'Not supported on this device');
    }
    if (!await source.hasPermission()) {
      return const CaptureResult(reason: 'SMS permission not granted');
    }
    // Only the senders the user tracks — never "anything that looks like a
    // bank", which let in shops' and apps' short codes too.
    final senders = [
      for (final r in await db.watchSenderRules().first)
        if (r.enabled) r.senderPattern,
    ];
    if (senders.isEmpty) {
      return const CaptureResult(reason: 'No bank senders picked');
    }

    final since = settings.lastMessageScanAt ??
        DateTime.now().subtract(firstScanWindow);

    final messages = await source.messagesSince(since, senders: senders);

    var ingested = 0;
    var autoFilled = 0;
    var skippedSender = 0;
    var rejected = 0;

    for (final msg in messages) {
      if (!tracksSender(msg.sender, senders)) {
        skippedSender++;
        continue;
      }

      switch (await _capture(msg, autoApprove: settings.autoApprove)) {
        case _Outcome.rejected:
          rejected++;
        case _Outcome.seen:
          break;
        case _Outcome.queued:
          ingested++;
        case _Outcome.autoFilled:
          ingested++;
          autoFilled++;
      }
    }

    // Advance the watermark to the newest message we actually processed —
    // never to `now`.
    //
    // The platform layer caps a batch (large inboxes), so `messages` may be a
    // prefix of what exists. Jumping the watermark to `now` would skip every
    // message beyond the cap, permanently. Moving it to the last processed
    // message means the next scan simply resumes where this one stopped.
    //
    // It also avoids losing a message that arrives *during* this scan.
    //
    // Drift stores DateTime as unix seconds, so this truncates down by up to
    // a second — erring towards re-reading a message rather than skipping one.
    // `ingestMessage` is idempotent (unique `dedupeKey`), so a re-read is free.
    if (messages.isNotEmpty) {
      await db.setLastMessageScanAt(messages.last.receivedAt);
    }

    return CaptureResult(
      scanned: messages.length,
      ingested: ingested,
      autoFilled: autoFilled,
      skippedSender: skippedSender,
      rejected: rejected,
    );
  }

  /// Queues notifications the Android listener captured. The listener already
  /// kept only allowed apps, so SMS sender rules don't apply, and the SMS
  /// scan's watermark is left alone. While capture is off they are dropped.
  ///
  /// The caller has taken these out of the native queue, so one that fails
  /// must not take the rest with it.
  Future<CaptureResult> ingestNotifications(
    List<BankNotification> notifications,
  ) async {
    final settings = await db.getSettings();
    if (!settings.messageCaptureEnabled) {
      return const CaptureResult(reason: 'Message capture is off');
    }

    var ingested = 0;
    var autoFilled = 0;
    var rejected = 0;

    for (final n in notifications) {
      try {
        final outcome = await _capture(
          rawMessageFor(n),
          autoApprove: settings.autoApprove,
        );
        switch (outcome) {
          case _Outcome.rejected:
            rejected++;
          case _Outcome.seen:
            break;
          case _Outcome.queued:
            ingested++;
          case _Outcome.autoFilled:
            ingested++;
            autoFilled++;
        }
      } catch (e, stack) {
        // The type only: a database error's text can quote the notification.
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: 'Notification capture failed: ${e.runtimeType}',
            stack: stack,
          ),
        );
      }
    }

    return CaptureResult(
      scanned: notifications.length,
      ingested: ingested,
      autoFilled: autoFilled,
      rejected: rejected,
    );
  }

  Future<_Outcome> _capture(RawMessage msg, {required bool autoApprove}) async {
    final result = parser.parse(msg);
    if (result is! ParsedMessage) return _Outcome.rejected;

    final id = await db.ingestMessage(msg, result);
    if (id == null) return _Outcome.seen; // already seen — idempotent

    if (autoApprove && await _tryAutoApprove(id, result)) {
      return _Outcome.autoFilled;
    }
    return _Outcome.queued;
  }

  /// Returns true when the card was auto-filled and posted.
  Future<bool> _tryAutoApprove(int pendingId, ParsedMessage parsed) async {
    // Guardrail 1: a shaky parse never posts by itself.
    if (parsed.confidence < kAutoApproveMinConfidence) return false;

    // Guardrail 2: only from a rule the user already taught us.
    final rule = await db.findMerchantRule(parsed.merchant);
    if (rule == null || !rule.autoApprove) return false;

    // Guardrail 3: we must know which account this hit.
    final card = await db.pendingById(pendingId);
    final accountId = card?.matchedAccountId ?? rule.accountId;
    if (accountId == null) return false;

    // Guardrail 4: never post a card the dedupe pass already flagged.
    if (card?.status == PendingStatus.duplicate) return false;

    // Guardrail 4b: OCR misreads an amount far more easily than the SMS
    // regex parser does (e.g. "500" read as "5OO") — a screenshot-derived
    // card always waits for a human, no matter how confident the parse.
    // Structurally redundant today (nothing routes a screenshot through this
    // scan path — see `share_intake.dart`) but kept as a hard stop so a
    // future wiring change can't silently start auto-posting them.
    if (card?.source == MessageSourceKind.screenshot) return false;

    // Guardrail 5: the learned category must match the message direction.
    final category = await db.categoryById(rule.categoryId);
    if (category == null) return false;
    final expected = AppDatabase.txTypeFor(parsed.direction);
    final matches = (expected == TxType.expense &&
            category.kind == CategoryKind.expense) ||
        (expected == TxType.income && category.kind == CategoryKind.income);
    if (!matches) return false;

    try {
      // A spend the bank told us about joins the mode (trip) that's ON,
      // same as one typed in.
      final modeId = await db.activeModeId();
      final txId = await db.approvePending(
        pendingId,
        categoryId: rule.categoryId,
        accountId: accountId,
        autoFilled: true,
        appliedRuleId: rule.id,
        modeId: modeId,
      );
      await db.applyStartingTags(txId, modeId);
      return true;
    } on ArgumentError {
      return false;
    }
  }
}
