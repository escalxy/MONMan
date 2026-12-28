import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../core/widgets/beta_badge.dart';
import '../../core/widgets/open_link.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../settings/settings_common.dart';
import 'notification_bridge.dart';
import 'notification_message.dart';
import 'parser/bank_templates.dart';

/// Settings → Advanced Features → Notification tracking (BETA).
///
/// Turns capture on, shows whether Android's Notification Access is granted,
/// and lists the apps the user added on top of the built-in bank and e-wallet
/// ones. The captures themselves are taken in by `XpencApp`.
class NotificationTrackingScreen extends ConsumerStatefulWidget {
  const NotificationTrackingScreen({super.key});

  @override
  ConsumerState<NotificationTrackingScreen> createState() =>
      _NotificationTrackingScreenState();
}

class _NotificationTrackingScreenState
    extends ConsumerState<NotificationTrackingScreen>
    with WidgetsBindingObserver {
  /// Null until first read.
  bool? _access;
  List<String> _custom = const [];

  /// Installed apps; read only once a name or the picker needs them.
  List<LaunchableApp> _apps = const [];
  bool _picking = false;

  NotificationBridge get _bridge => ref.read(notificationBridgeProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from system settings, where access may just have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final bridge = _bridge;
    final access = await bridge.hasAccess();
    final custom = await bridge.customPackages();
    if (!mounted) return;
    setState(() {
      _access = access;
      _custom = custom;
    });
    if (custom.isEmpty || _apps.isNotEmpty) return;
    final apps = await bridge.launchableApps();
    if (mounted) setState(() => _apps = apps);
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAccessSettings() async {
    if (await _bridge.openAccessSettings() || !mounted) return;
    _say(tr("Couldn't open Android's Notification Access settings"));
  }

  Future<void> _addApp() async {
    if (_picking) return;
    setState(() => _picking = true);
    final apps = await _bridge.launchableApps();
    if (!mounted) return;
    setState(() {
      _picking = false;
      _apps = apps;
    });
    if (apps.isEmpty) {
      _say(tr("Couldn't read the list of installed apps"));
      return;
    }
    final choices = [
      for (final a in apps)
        if (!kNotificationSenders.containsKey(a.packageName) &&
            !_custom.contains(a.packageName))
          a,
    ];
    final picked = await showAppSheet<LaunchableApp>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _AppPicker(apps: choices),
    );
    if (picked == null || !mounted) return;
    final saved = await _bridge.addCustomPackage(picked.packageName);
    if (!mounted) return;
    if (saved == null) {
      _say(tr("Couldn't add {0}", [picked.appName]));
      return;
    }
    setState(() => _custom = saved);
  }

  Future<void> _removeApp(String packageName) async {
    final saved = await _bridge.removeCustomPackage(packageName);
    if (!mounted) return;
    if (saved == null) {
      _say(tr("Couldn't remove that app"));
      return;
    }
    setState(() => _custom = saved);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final settings = ref.watch(settingsProvider).valueOrNull;

    return Scaffold(
      appBar: const AppTopBar(title: Tr('Notification tracking')),
      body: ListView(
        // Explicit padding drops ListView's nav-bar inset; re-add it (#137).
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          32 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          _Intro(muted: muted),
          const SizedBox(height: 12),
          _controls(context, settings, muted),
          settingsSectionLabel(context, tr('Apps you added')),
          _customApps(muted),
          const SizedBox(height: 16),
          _Footer(muted: muted),
        ],
      ),
    );
  }

  Widget _controls(
    BuildContext context,
    SettingRow? settings,
    TextStyle? muted,
  ) {
    final enabled = settings?.messageCaptureEnabled ?? false;
    final access = _access;
    final pending = ref.watch(pendingCountProvider);
    return AppCard(
      child: Column(
        children: [
          AppSwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            secondary: const AppIcon(Icons.notifications_active_outlined),
            title: const Tr('Track bank notifications'),
            subtitle: Text(
              enabled && access == false
                  ? tr('On, but nothing is read until you allow Notification '
                        'Access below')
                  : tr('Turns payment notifications into Review Inbox cards'),
              style: muted,
            ),
            value: enabled,
            onChanged: settings == null
                ? null
                : (v) => ref.read(dbProvider).setMessageCaptureEnabled(v),
          ),
          Divider(height: 1, indent: 60),
          AppListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const AppIcon(Icons.shield_outlined),
            title: const Tr('Notification Access'),
            subtitle: Text(
              switch (access) {
                null => tr('Checking…'),
                true => tr('Allowed'),
                false => tr(
                  'Not allowed. If Android says “Restricted setting”, open '
                  'MONMan\'s App info, tap ⋮ and allow restricted settings.',
                ),
              },
              style: muted,
            ),
            trailing: TextButton(
              onPressed: _openAccessSettings,
              child: const Tr('Open settings'),
            ),
          ),
          Divider(height: 1, indent: 60),
          AppSwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            secondary: const AppIcon(Icons.bolt_outlined),
            title: const Tr('Auto-add payees you taught MONMan'),
            subtitle: Tr(
              'Only a payee you ticked "Remember" for, read with confidence '
              'into a known account. Everything else waits for you.',
              style: muted,
            ),
            value: settings?.autoApprove ?? false,
            onChanged: enabled
                ? (v) => ref.read(dbProvider).setAutoApprove(v)
                : null,
          ),
          Divider(height: 1, indent: 60),
          AppListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const AppIcon(Icons.inbox_outlined),
            title: const Tr('Review Inbox'),
            subtitle: Text(
              pending == 0
                  ? tr('Nothing waiting')
                  : plural(pending, '1 waiting for you', '{0} waiting for you'),
              style: muted,
            ),
            trailing: const AppIcon(Icons.chevron_right_rounded),
            onTap: () => context.push('/inbox'),
          ),
        ],
      ),
    );
  }

  Widget _customApps(TextStyle? muted) {
    final names = {for (final a in _apps) a.packageName: a.appName};
    return AppCard(
      child: Column(
        children: [
          for (final package in _custom) ...[
            AppListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: const AppIcon(Icons.apps_rounded),
              title: Text(names[package] ?? package),
              subtitle: Text(package, style: muted),
              trailing: IconButton(
                tooltip: tr('Remove'),
                icon: const AppIcon(Icons.close_rounded),
                onPressed: () => _removeApp(package),
              ),
            ),
            Divider(height: 1, indent: 60),
          ],
          AppListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const AppIcon(Icons.add_rounded),
            title: const Tr('Add an app'),
            subtitle: Tr(
              'For an m-banking or e-wallet app that isn\'t built in',
              style: muted,
            ),
            trailing: _picking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: _addApp,
          ),
        ],
      ),
    );
  }
}

/// The installed apps not read yet, searchable. Pops the one tapped.
class _AppPicker extends StatefulWidget {
  const _AppPicker({required this.apps});

  final List<LaunchableApp> apps;

  @override
  State<_AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends State<_AppPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final a in widget.apps)
        if (a.appName.toLowerCase().contains(q) ||
            a.packageName.toLowerCase().contains(q))
          a,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: (media.size.height - media.viewInsets.bottom) * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: TextField(
                key: const Key('app-picker-search'),
                decoration: InputDecoration(
                  labelText: tr('Search apps'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Tr('No matching apps'))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) => AppListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                        ),
                        title: Text(shown[i].appName),
                        subtitle: Text(shown[i].packageName),
                        onTap: () => Navigator.pop(context, shown[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.muted});

  final TextStyle? muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Tr(
                    'App notification capture',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const BetaBadge(),
              ],
            ),
            const SizedBox(height: 8),
            Tr(
              'MONMan reads payment notifications from BCA, BRI, BNI, Livin\' '
              'by Mandiri, Bank Jago, SeaBank, blu, Aladin, GoPay, DANA, OVO, '
              'ShopeePay, LinkAja and the apps you add. Nothing is added to '
              'your accounts until you approve it, unless you turn on '
              'auto-add.',
              style: muted?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 8),
            Tr(
              'Notifications wait in memory until MONMan takes them in. Open '
              'MONMan now and then: if Android closes it first, they are lost.',
              style: muted?.copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.muted});

  final TextStyle? muted;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          AppListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const AppIcon(Icons.forum_outlined),
            title: const Tr('Bank missing or read wrong?'),
            subtitle: Tr('Share a redacted sample on GitHub.', style: muted),
            trailing: const AppIcon(Icons.open_in_new_rounded, size: 18),
            onTap: () => openLink(context, kBankSupportIssueUrl),
          ),
          Divider(height: 1, indent: 60),
          AppListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const AppIcon(Icons.lock_outline_rounded),
            title: const Tr('Stays on this phone'),
            subtitle: Tr(
              'MONMan cannot connect to the internet, so no notification is '
              'ever uploaded. OTPs, offers and other apps are ignored.',
              style: muted,
            ),
          ),
        ],
      ),
    );
  }
}
