import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/branding/app_info.dart';
import '../../core/branding/brand_mark.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../core/widgets/open_link.dart';
import '../../core/l10n/l10n.dart';

/// Who made this, which build you are looking at, and where the source lives.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppTopBar(title: const Tr('About')),
      // Not a `SafeArea` — on some 3-button-nav devices its reported inset
      // doesn't clear the nav bar (GitHub #53, the same class of bug as
      // #14). Adding the inset explicitly is the pattern that actually held
      // up for that one.
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          40 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
            const SizedBox(height: 12),
            const Center(child: BrandMark(size: 92)),
            const SizedBox(height: 20),
            const Center(child: BrandWordmark(fontSize: 34)),
            const SizedBox(height: 8),
            Center(
              child: Tr(
                AppInfo.tagline,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Center(child: _VersionPill()),
            const SizedBox(height: 28),

            AppCard(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Tr(
                  AppInfo.description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ),
            ),

            _sectionLabel(context, tr('Developer')),
            AppCard(
              child: Column(
                children: [
                  const _PersonTile(
                    initials: 'A',
                    name: AppInfo.developer,
                    role: AppInfo.developerRole,
                  ),
                  Divider(height: 1, indent: 60),
                  _LinkTile(
                    icon: Icons.alternate_email_rounded,
                    label: tr('GitHub'),
                    value: '@${AppInfo.githubHandle}',
                    url: AppInfo.githubUrl,
                  ),
                ],
              ),
            ),

            // MONMan is based on XPENC (MIT License): its developer and its
            // source stay credited here rather than under MONMan's developer.
            _sectionLabel(context, tr('Original project')),
            AppCard(
              child: Column(
                children: [
                  _PersonTile(
                    initials: 'YP',
                    name: AppInfo.upstreamDeveloper,
                    role: tr('Based on {0} by {1} ({2})', [
                      AppInfo.upstreamName,
                      AppInfo.upstreamDeveloper,
                      AppInfo.licenseName,
                    ]),
                  ),
                  Divider(height: 1, indent: 60),
                  _LinkTile(
                    icon: Icons.code_rounded,
                    label: tr('Source code'),
                    value: 'PATILYASHH/XPENC',
                    url: AppInfo.repoUrl,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),
            Center(
              child: Text(
                AppInfo.copyright,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

/// A person credited on the About screen: initials, name, and their part.
class _PersonTile extends StatelessWidget {
  const _PersonTile({
    required this.initials,
    required this.name,
    required this.role,
  });

  final String initials;
  final String name;
  final String role;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return AppListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: CircleAvatar(
        backgroundColor: cs.onSurface,
        child: Text(
          initials,
          style: TextStyle(
            color: cs.surface,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      title: Text(
        name,
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        role,
        style: theme.textTheme.bodySmall?.copyWith(
          color: cs.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Tap to copy — a bug report is useless without the exact build.
class _VersionPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () async {
        await Clipboard.setData(
          const ClipboardData(text: '${AppInfo.name} ${AppInfo.versionLabel}'),
        );
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Tr('Version copied')));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: cs.outline),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          tr('Version {0}', [AppInfo.versionLabel]),
          style: theme.textTheme.labelMedium?.copyWith(
            color: cs.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A row that opens [url] — in the browser, or copies it when nothing can.
class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.url,
  });

  final IconData icon;
  final String label;
  final String value;
  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return AppListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: AppIcon(icon),
      title: Text(
        label,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        value,
        style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
      ),
      trailing: AppIcon(
        Icons.open_in_new_rounded,
        size: 18,
        color: cs.onSurfaceVariant,
      ),
      onTap: () => openLink(context, url),
    );
  }
}
