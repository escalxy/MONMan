import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/app_surfaces.dart';
import '../../data/providers.dart';
import 'settings_common.dart';
import '../../core/l10n/l10n.dart';

/// Persons — how repayments post, and the payment methods & personal IDs
/// used to request money from someone who owes you. A method's enable
/// switch sits right above its own ID field so turning one on and filling
/// it in is a single scroll stop, not two separate cards.
class PersonsSettingsScreen extends ConsumerWidget {
  const PersonsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final countRepaymentsAsIncome = ref.watch(countRepaymentsAsIncomeProvider);
    final myUpiName = ref.watch(myUpiNameProvider);
    final myPaypal = ref.watch(myPaypalProvider);
    final myVenmo = ref.watch(myVenmoProvider);
    final myCashapp = ref.watch(myCashappProvider);
    final myRevolut = ref.watch(myRevolutProvider);
    final paypalEnabled = ref.watch(paypalEnabledProvider);
    final venmoEnabled = ref.watch(venmoEnabledProvider);
    final cashappEnabled = ref.watch(cashappEnabledProvider);
    final revolutEnabled = ref.watch(revolutEnabledProvider);

    return Scaffold(
      appBar: AppTopBar(title: const Tr('Payment methods')),
      body: ListView(
        // Explicit padding drops ListView's nav-bar inset; re-add it (#137).
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          32 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          AppCard(
            child: AppSwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              secondary: const AppIcon(Icons.handshake_outlined),
              title: const Tr('Count repayments as money in'),
              subtitle: Tr(
                'Offers "Mark as repaid" on a person\'s page — a repayment '
                'posts as money in under a category you choose, instead of '
                'staying off money in/out like lending normally does.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              value: countRepaymentsAsIncome,
              onChanged: (v) =>
                  ref.read(dbProvider).setCountRepaymentsAsIncome(v),
            ),
          ),

          settingsSectionLabel(context, tr('Payment methods')),
          AppCard(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Tr(
                'Turn off any method not used or supported where you are — '
                'it disappears from person pages instead of sitting there '
                'disabled. Turn one on to fill in your own ID for it.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                // Stored as `myUpiName` (the column predates this tile);
                // shares and requests read it as "my" name.
                AppListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const AppIcon(Icons.person_outline_rounded),
                  title: const Tr('Your name'),
                  subtitle: Text(
                    (myUpiName?.isNotEmpty ?? false)
                        ? myUpiName!
                        : tr('Shown to whoever pays your request'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  trailing: const AppIcon(Icons.chevron_right_rounded),
                  onTap: () => _showMyIdDialog(
                    context,
                    ref,
                    title: tr('Your name'),
                    hintText: tr('e.g. Ditya'),
                    currentId: myUpiName,
                    onSave: (name) => ref.read(dbProvider).setMyUpiName(name),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                AppSwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: const Tr('PayPal'),
                  subtitle: const Tr('Worldwide'),
                  value: paypalEnabled,
                  onChanged: (v) => ref.read(dbProvider).setPaypalEnabled(v),
                ),
                if (paypalEnabled) ...[
                  Divider(height: 1, indent: 16),
                  AppListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: const AppIcon(Icons.attach_money_rounded),
                    title: const Tr('My PayPal.me ID'),
                    subtitle: Text(
                      (myPaypal?.isNotEmpty ?? false)
                          ? myPaypal!
                          : tr('Needed for the Beta "Request" button on a '
                                'person who owes you'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    trailing: const AppIcon(Icons.chevron_right_rounded),
                    onTap: () => _showMyIdDialog(
                      context,
                      ref,
                      title: tr('My PayPal.me ID'),
                      hintText: tr('e.g. yourname'),
                      currentId: myPaypal,
                      onSave: (id) => ref.read(dbProvider).setMyPaypal(id),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                AppSwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: const Tr('Venmo'),
                  subtitle: const Text('US'),
                  value: venmoEnabled,
                  onChanged: (v) => ref.read(dbProvider).setVenmoEnabled(v),
                ),
                if (venmoEnabled) ...[
                  Divider(height: 1, indent: 16),
                  AppListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: const AppIcon(Icons.attach_money_rounded),
                    title: const Tr('My Venmo username'),
                    subtitle: Text(
                      (myVenmo?.isNotEmpty ?? false)
                          ? myVenmo!
                          : tr('Needed for the Beta "Request" button on a '
                                'person who owes you (US)'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    trailing: const AppIcon(Icons.chevron_right_rounded),
                    onTap: () => _showMyIdDialog(
                      context,
                      ref,
                      title: tr('My Venmo username'),
                      hintText: tr('e.g. rahul'),
                      currentId: myVenmo,
                      onSave: (id) => ref.read(dbProvider).setMyVenmo(id),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                AppSwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: const Tr('Cash App'),
                  subtitle: const Text('US'),
                  value: cashappEnabled,
                  onChanged: (v) => ref.read(dbProvider).setCashappEnabled(v),
                ),
                if (cashappEnabled) ...[
                  Divider(height: 1, indent: 16),
                  AppListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: const AppIcon(Icons.attach_money_rounded),
                    title: const Tr('My Cash App cashtag'),
                    subtitle: Text(
                      (myCashapp?.isNotEmpty ?? false)
                          ? myCashapp!
                          : tr('Needed for the Beta "Request" button on a '
                                'person who owes you (US)'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    trailing: const AppIcon(Icons.chevron_right_rounded),
                    onTap: () => _showMyIdDialog(
                      context,
                      ref,
                      title: tr('My Cash App cashtag'),
                      hintText: r'e.g. $rahul',
                      currentId: myCashapp,
                      onSave: (id) => ref.read(dbProvider).setMyCashapp(id),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                AppSwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: const Tr('Revolut'),
                  subtitle: const Tr('Europe'),
                  value: revolutEnabled,
                  onChanged: (v) => ref.read(dbProvider).setRevolutEnabled(v),
                ),
                if (revolutEnabled) ...[
                  Divider(height: 1, indent: 16),
                  AppListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: const AppIcon(Icons.attach_money_rounded),
                    title: const Tr('My Revolut.me username'),
                    subtitle: Text(
                      (myRevolut?.isNotEmpty ?? false)
                          ? myRevolut!
                          : tr('Needed for the Beta "Request" button on a '
                                'person who owes you (Europe)'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    trailing: const AppIcon(Icons.chevron_right_rounded),
                    onTap: () => _showMyIdDialog(
                      context,
                      ref,
                      title: tr('My Revolut.me username'),
                      hintText: tr('e.g. rahul'),
                      currentId: myRevolut,
                      onSave: (id) => ref.read(dbProvider).setMyRevolut(id),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Shared single-field dialog for the user's own name and each payment
  /// method's own ID.
  Future<void> _showMyIdDialog(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String hintText,
    required String? currentId,
    required Future<void> Function(String? id) onSave,
  }) async {
    final result = await showAppDialog<String>(
      context: context,
      builder: (_) =>
          _MyIdDialog(title: title, hintText: hintText, currentId: currentId),
    );
    if (result == null) return;

    final id = result.trim();
    await onSave(id.isEmpty ? null : id);
  }
}

/// A `StatefulWidget`, not a bare controller disposed right after
/// `showDialog` resolves — that races the dialog's own closing animation:
/// the route pops (resolving the `Future`) before the still-visible
/// `TextField` finishes its exit transition, so a controller disposed
/// immediately can be torn down while still attached to it. Owning it in
/// `State.dispose()` ties its lifetime to the framework's own unmount
/// timing instead, which is always correct.
class _MyIdDialog extends StatefulWidget {
  const _MyIdDialog({
    required this.title,
    required this.hintText,
    required this.currentId,
  });

  final String title;
  final String hintText;
  final String? currentId;

  @override
  State<_MyIdDialog> createState() => _MyIdDialogState();
}

class _MyIdDialogState extends State<_MyIdDialog> {
  late final _controller = TextEditingController(text: widget.currentId ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: widget.title,
          hintText: widget.hintText,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Tr('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Tr('Save'),
        ),
      ],
    );
  }
}
