
<div align="center">

# MONMan

[![Release](https://img.shields.io/github/v/release/escalxy/MONMan?label=release&color=white&labelColor=black)](https://github.com/escalxy/MONMan/releases/latest)
[![CI](https://github.com/escalxy/MONMan/actions/workflows/ci.yml/badge.svg)](https://github.com/escalxy/MONMan/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-white?labelColor=black)](LICENSE)

### Offline-first personal finance for Indonesia.
Income, expenses, transfers, budgets and dues — all on-device. Nothing is ever uploaded.

[⬇️ Download APK](https://github.com/escalxy/MONMan/releases/latest) · [🐛 Report a bug](../../issues/new?template=bug_report.yml) · [✨ Request a feature](../../issues/new?template=feature_request.yml) · [🏦 Add your bank](../../issues/new?template=bank_support.yml)

</div>

> **Net worth = the sum of all account balances.** A transfer leaves it
> unchanged, income raises it, expense lowers it — enforced everywhere, so the
> ledger never lies to you. Amounts are integer minor units, never floats.
> Full design rationale: [structure.md](structure.md).

## Highlights

- 💳 **Honest accounts** — Cash / Bank / Card / Prepaid, with debit cards & e-wallets as linked instruments so money is never double-counted
- 🎯 **Budgets & Envelope Mode** — per-category caps, live progress, 80%/overspend alerts, opt-in "every rupiah has a job"
- 🐷 **Goals & Loans**, 🛍️ **Shopping lists**, 📅 **Calendar & reminders**, 🔒 **PIN + biometric lock**
- 📩 **Share it in** — bank SMS or a payment screenshot, parsed on-device (no `READ_SMS`, no network)
- 👥 **Persons** — dues/loans with running balances, group splits and settle-up
- 🧮 **Indonesian calculators** — PPh 21, PPN, deposito/time deposit with the 20% final interest tax, loans with flat or effective interest
- 📊 **Insights** — pie/trend charts, per-account reports, downloadable PDF
- 📨 **Auto money tracking** (BETA, SMS build) — reads Indonesian bank/e-wallet SMS only from the senders you pick, using the [bank templates](../../issues/new?template=bank_support.yml) people share
- 💾 **Backup & export** — JSON backup + spreadsheet-ready CSV, with auto-backup and retention
- 🎨 **Classic, Noir and Glass themes**, 📱 **home screen widgets**, ➕ customizable bottom nav

Full feature list and every decision behind it: [structure.md](structure.md) · [CHANGELOG.md](CHANGELOG.md)

## Download

Grab an APK from [GitHub Releases](https://github.com/escalxy/MONMan/releases/latest). Every release ships `SHA256SUMS.txt`.

> APKs signed with different keys won't update over each other — **Backup → export JSON**, uninstall, reinstall, restore.

## Privacy

Everything lives in the app's private on-device SQLite database. No server, no analytics; release builds don't request the `INTERNET` permission, and `READ_SMS` is only in the separate SMS build. [PRIVACY.md](PRIVACY.md) · [SECURITY.md](SECURITY.md)

## Contributing

Contributions are welcome — the highest-impact one is [adding an SMS template for your bank](../../issues/new?template=bank_support.yml).

📖 [CONTRIBUTING.md](CONTRIBUTING.md) (setup & PR checklist) · 🤝 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) · 📦 [docs/RELEASING.md](docs/RELEASING.md)

A ⭐, a bug report or [a bank SMS sample](../../issues/new?template=bank_support.yml) helps.

## Credits & License

**MONMan** is developed by **[escalxy](https://github.com/escalxy)**. It is based on **[XPENC](https://github.com/PATILYASHH/XPENC)** by **Yash Patil** ([ExoSynk Labs](https://github.com/ExoSynkLabs)).

Released under the **[MIT License](LICENSE)**. The original copyright notice, `Copyright (c) 2026 Yash Patil`, is kept as the license requires, followed by `Copyright (c) 2026 escalxy`.

---

<div align="center">

**[MIT](LICENSE) © 2026 Yash Patil** — GitHub [@PATILYASHH](https://github.com/PATILYASHH) · LinkedIn [in/patilyasshh](https://www.linkedin.com/in/patilyasshh/)

</div>
