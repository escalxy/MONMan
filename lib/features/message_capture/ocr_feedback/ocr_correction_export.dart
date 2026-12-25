import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import '../../../core/branding/app_info.dart';
import '../../../data/database.dart';

/// Builds the JSON payload a batch of corrections is sent as. Only text —
/// the source screenshot is never included. See
/// docs/superpowers/specs/2026-08-14-ocr-corrections-design.md.
String buildOcrCorrectionsJson(List<OcrCorrectionRow> rows) {
  final payload = {
    'appVersion': AppInfo.version,
    'corrections': [
      for (final row in rows)
        {
          'appLabel': row.appLabel,
          'country': row.country,
          'rawOcrText': row.rawOcrText,
          'wasCorrect': row.wasCorrect,
          'extracted': {
            'amount': row.extractedAmount,
            'direction': row.extractedDirection,
            'payee': row.extractedPayee,
            'reference': row.extractedReference,
          },
          'corrected': {
            'amount': row.correctedAmount,
            'direction': row.correctedDirection,
            'payee': row.correctedPayee,
            'reference': row.correctedReference,
          },
        },
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(payload);
}

/// Opens the OS share sheet with [rows] as OCR-correction text, so the user
/// picks where it goes. There is no pre-filled recipient, and MONMan's own
/// code never makes a network call — see the privacy note in the design
/// spec.
Future<void> shareOcrCorrections(List<OcrCorrectionRow> rows) async {
  if (rows.isEmpty) return;
  final body = buildOcrCorrectionsJson(rows);
  final subject = 'MONMan OCR corrections (${rows.length})';
  await SharePlus.instance.share(
    ShareParams(text: '$subject\n\n$body', subject: subject),
  );
}
