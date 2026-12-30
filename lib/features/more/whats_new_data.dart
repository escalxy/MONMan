import 'package:flutter/material.dart';

import '../../core/platform/distribution.dart';
import '../../core/platform/platform_features.dart';
import '../../core/l10n/l10n.dart';

/// One line item on the What's New screen — what shipped, where to find it,
/// and what it actually does. Updated by hand alongside CHANGELOG.md each
/// release; there's no automated link between the two (see CHANGELOG.md for
/// the full, dated history — this is just the current version's highlights,
/// written for someone opening the app, not reading a changelog).
class WhatsNewEntry {
  const WhatsNewEntry({
    required this.icon,
    required String title,
    required String location,
    required String description,
    this.aboutConectr = false,
    this.androidOnly = false,
  }) : _title = title,
       _location = location,
       _description = description;

  final IconData icon;
  final String _title;
  String get title => tr(_title);

  /// Where to find it, e.g. "Persons → tap a person".
  final String _location;
  String get location => tr(_location);
  final String _description;
  String get description => tr(_description);

  /// News of a feature that works with the CONECTR app — left out of
  /// builds that mustn't promote it ([Distribution.promotesConectr]).
  final bool aboutConectr;

  /// News of what only the Android app has (such as sharing into MONMan) —
  /// left out on iPhone and MONMan web.
  final bool androidOnly;
}

/// This version's entries, as this build may show them.
List<WhatsNewEntry> get whatsNewEntries => [
  for (final e in _whatsNewEntries)
    if ((!e.aboutConectr || Distribution.promotesConectr) &&
        (!e.androidOnly || PlatformFeatures.isAndroid))
      e,
];

const _whatsNewEntries = <WhatsNewEntry>[
  WhatsNewEntry(
    icon: Icons.notifications_active_outlined,
    title: 'Notification tracking',
    androidOnly: true,
    location: 'Settings → Advanced Features → Notification tracking',
    description:
        'With Notification Access, MONMan tracks your bank and e-wallet '
        'transaction notifications automatically and turns them into Review '
        'Inbox cards, on this phone.',
  ),
];
