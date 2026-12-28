# MONMan Privacy Policy

**Effective date:** 24 December 2026
**Applies to:** MONMan for Android (package name `com.monman.app`)
**Developer:** escalxy
**Contact:** <https://github.com/escalxy/MONMan/issues> (security issues: see [SECURITY.md](SECURITY.md))

## The short version

MONMan is 100% offline. Everything you enter stays on your phone. The app has
**no server, no user accounts, no analytics, no crash reporting and no ads**,
and it does not collect or send your data to the developer or anyone else.
Release builds do not request the `INTERNET` permission (it is removed from
the app's manifest); only developer debug/profile builds add it.

## What is stored, and where

Accounts, transactions, budgets, persons and their dues, reminders and app
settings are kept in a private SQLite database inside the app's own storage.
Receipt and person photos you attach are saved as image files in that same
private app storage, not inside the database. Android keeps this storage
away from other apps. The developer cannot see, access or recover it.

## Permissions

| Permission | Why |
|---|---|
| `POST_NOTIFICATIONS` (asked at runtime) | Budget alerts and the reminders you set. Deny it and the app works without notifications. |
| `RECEIVE_BOOT_COMPLETED` | Re-schedules your local reminders after a restart. |
| `CAMERA` (asked at runtime) | Only for "Take photo" on a receipt. The photo is saved in the app's private storage. |
| `READ_CONTACTS` (asked at runtime) | Only for "Pick from contacts" when adding a person. Only the one contact you pick (name, number, photo) is copied into the app. |
| `RECORD_AUDIO` (asked at runtime) | Only for voice add, using Android's on-device recognizer (Android 12+). Audio is not saved or sent. Voice add is offered only for supported home countries, which today does not include Indonesia. |
| `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE` | Only on old Android versions (up to 12 / up to 10), for the backup folder. |
| Biometric | Added by the biometric-unlock library, used only if you turn on fingerprint/face unlock. MONMan only learns whether the check passed. |
| `READ_SMS` / `RECEIVE_SMS` | **Not requested by any MONMan build.** MONMan cannot read your SMS inbox. You can still share a bank message into MONMan yourself. |
| Notification Access (optional, granted in Android settings) | Only for Notification tracking (BETA). MONMan reads notifications from a built-in list of Indonesian bank and e-wallet apps plus the apps you add, and ignores other apps, OTPs and offers. Waiting notifications are held in memory. A recognised payment is saved, with its notification text, in the app's database, so your backups include it. |

Libraries may add standard install-time permissions (for example to deliver
reminders on time); none of them gives access to your data. You can review the
optional permissions in **Settings → Permissions**.

## Sharing you start yourself

Nothing leaves the app unless you tap a button to share it:

- exported CSV, JSON and PDF files and share cards go to the Android share
  sheet (or a WhatsApp/SMS shortcut), and you pick where they go;
- OCR corrections are shared as text only (never the image), through the share
  sheet;
- links (for example the source-code link or "request a bank") open in your
  browser — the app itself downloads nothing.

Exported files contain your records in readable form, so treat them as
sensitive.

## Backups

Backups are written on the phone, to the `Download/BACKUP XPENC` folder by
default (the name is kept so older backups keep working) or another folder
inside Download that you pick. You can lock them with a password. Android's own
system backup may also include the app's data, depending on your device
settings; that backup is run by Android/Google, not by MONMan.

## Optional Connector app

Connector is a separate app (package `com.yash.xpenc.conectr`), not made by
MONMan. Only if it is installed on the same Android phone:

- MONMan can read your Connector friends list on the phone, to link a person;
- an entry you choose to share with a linked person is handed to Connector,
  which stores it on its own server so that friend can see it;
- MONMan can take in a backup Connector pulled from your other phone.

If Connector is not installed, none of this happens. Your upcoming dues
(bills, reminders, what people owe) are never handed to Connector or any
other app; they stay on your phone.

## Web build

If you use the web build, your data stays in that browser's storage. It goes
online only if you turn on Connector there yourself (GitHub sign-in through
Supabase, with your backup kept in a private GitHub repository of yours).

## Keeping and deleting your data

Your data stays until you remove it: delete records in the app, clear the
app's data in Android settings, or uninstall the app. There is no server copy
and no account to close.

## Children

MONMan is a personal finance tool for adults and collects no data from anyone.

## Open source

MONMan is open source under the MIT License, at
<https://github.com/escalxy/MONMan>. It is based on XPENC by Yash Patil.
Every claim here can be checked in the code.

## Changes

Changes to this policy are published in this file with a new effective date.
