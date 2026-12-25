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
  static const tagline = 'Kelola keuanganmu, offline & privat.';

  /// Shown under the wordmark on the About screen.
  static const description =
      'Pengelola keuangan pribadi 100% offline. Catatan, anggaran, dan '
      'tagihan tersimpan di perangkat ini — tidak ada yang diunggah.';

  // ── Version ────────────────────────────────────────────────────────────────
  static const version = '1.6.7';
  static const buildNumber = 37;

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

  static const linkedinHandle = 'patilyasshh';
  static const linkedinUrl = 'https://www.linkedin.com/in/patilyasshh/';

  static const sponsorUrl = 'https://github.com/sponsors/PATILYASHH';

  /// For bug reports, feedback and suggestions about XPENC (or any other
  /// project) — not the original developer's personal inbox.
  static const feedbackEmail = 'feedback.yashpatil@gmail.com';

  /// The original developer's personal contact, for anything that isn't
  /// project feedback.
  static const personalEmail = 'patilyasshh@gmail.com';

  // ── Project ────────────────────────────────────────────────────────────────
  /// Where this build's source lives.
  static const repoUrl = 'https://github.com/PATILYASHH/XPENC';

  /// The project website — features, downloads, FAQ.
  static const websiteUrl = 'https://xpenc.in';

  /// Every category template from the XPENC-Templates repo, previewed and
  /// ready to download for Import from file (GitHub #187).
  static const templatesUrl = '$websiteUrl/templates';

  /// Language packs to import from Settings → Language (GitHub #191).
  static const languagesUrl = '$websiteUrl/languages';

  /// New issue with a template picker (bug / feature / bank support).
  static const issuesUrl = '$repoUrl/issues/new/choose';

  /// Latest published APKs + SHA-256 checksums.
  static const releasesUrl = '$repoUrl/releases/latest';

  /// Android application id — the same on Play and F-Droid.
  static const packageId = 'com.monman.app';

  /// Play Store listing. The `market://` form opens the Play Store app
  /// directly; the https one is the fallback and what gets shared.
  static const playStoreUrl =
      'https://play.google.com/store/apps/details?id=$packageId';
  static const playStoreMarketUrl = 'market://details?id=$packageId';

  static const fdroidUrl = 'https://f-droid.org/packages/$packageId/';

  /// What "Share MONMan" sends.
  static const shareText =
      'I track my money with $name — offline, private, no ads. '
      'Get it on Google Play: $playStoreUrl';

  static const licenseName = 'MIT License';
  static const licenseUrl = '$repoUrl/blob/master/LICENSE';

  /// Mirrors the two copyright lines in LICENSE.
  static const copyright = '© 2026 Yash Patil · escalxy';

  // ── ExoSynk Labs ───────────────────────────────────────────────────────────
  /// The ExoSynk team's apps — XPENC, CONECTR, FITNS. Spelt as their page
  /// spells it.
  static const labsName = 'ExoSynk Labs';
  static const labsUrl = 'https://exosynk.com/exosynk-labs';

  // ── Community (XPENC's channels) ───────────────────────────────────────────
  static const instagramHandle = 'xpenc.in';
  static const instagramUrl = 'https://www.instagram.com/xpenc.in/';

  static const whatsappChannelUrl =
      'https://whatsapp.com/channel/0029VbDHdIx60eBiQTTW4L1y';

  static const redditHandle = 'XPENC';
  static const redditUrl = 'https://www.reddit.com/user/XPENC/';

  /// Public page to leave a review — same one linked from the website.
  static const testimonialUrl = 'https://testimonial.to/xpenc/';
}
