/// Everything the app knows about itself and who made it.
///
/// MONMan is a fork of XPENC by Yash Patil / ExoSynk Labs, adapted for
/// Indonesian users. All original attribution is preserved below.
///
/// [version] and [buildNumber] mirror the `version:` line in `pubspec.yaml`.
/// They are constants rather than a `package_info_plus` lookup on purpose: that
/// plugin answers over a platform channel, which means every widget test that
/// renders the About screen would need a mock, and the value would be
/// unavailable in a pure Dart test. `test/branding_test.dart` parses the
/// pubspec and fails the build if these ever drift out of sync — which buys the
/// same guarantee as the plugin, for no dependency and no mocking.
class AppInfo {
  const AppInfo._();

  static const name = 'MONMan';
  static const tagline = 'Manage your money, offline & private.';

  /// Shown under the wordmark on the About screen.
  static const description =
      'A 100% offline personal money manager. Entries, budgets and bills '
      'stay on this device — nothing is uploaded.';

  // ── Version ────────────────────────────────────────────────────────────────
  static const version = '1.0.0';
  static const buildNumber = 1;

  /// `1.0.0 (build 1)` — the string a bug report should quote.
  static const versionLabel = '$version (build $buildNumber)';

  // ── Developer ──────────────────────────────────────────────────────────────
  /// Who develops MONMan. The GitHub account is the owner of this repo
  /// (github.com/escalxy/MONMan).
  static const developer = 'escalxy';
  static const developerRole = 'Developer $name';

  static const githubHandle = 'escalxy';
  static const githubUrl = 'https://github.com/escalxy';

  // ── Original project: XPENC by Yash Patil (MIT License) ────────────────────
  /// MONMan is based on XPENC. The contacts below belong to that project and
  /// its developer; the About screen lists them under "Original project",
  /// never as MONMan's own.
  static const upstreamName = 'XPENC';
  static const upstreamDeveloper = 'Yash Patil';

  static const upstreamGithubHandle = 'PATILYASHH';
  static const upstreamGithubUrl = 'https://github.com/PATILYASHH';

  // ── Project ────────────────────────────────────────────────────────────────
  /// Where the original source lives (the About attribution link).
  static const repoUrl = 'https://github.com/PATILYASHH/XPENC';

  /// New issue with a template picker (bug / feature / bank support), on
  /// MONMan's own repo.
  static const issuesUrl =
      'https://github.com/escalxy/MONMan/issues/new/choose';

  /// Latest published MONMan APKs, on MONMan's own repo.
  static const releasesUrl =
      'https://github.com/escalxy/MONMan/releases/latest';

  static const licenseName = 'MIT License';
  static const licenseUrl = '$repoUrl/blob/master/LICENSE';

  /// Mirrors the two copyright lines in LICENSE.
  static const copyright = '© 2026 Yash Patil · escalxy';
}
