package com.monman.app

import android.app.Notification
import android.content.Context
import android.content.SharedPreferences
import android.content.pm.ApplicationInfo
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

/**
 * Reads notifications posted by Indonesian bank and e-wallet apps so they can
 * later become review cards (the Play-compliant replacement for SMS capture
 * described in MainActivity.kt).
 *
 * Android only binds this service after the user grants notification access
 * in system settings (BIND_NOTIFICATION_LISTENER_SERVICE in the manifest).
 * Nothing leaves the device: captures go only to the app's own Flutter side
 * through [NotificationRelay]. Everything that is not a plausible transaction from an
 * allowlisted app is dropped here: other apps, ongoing/foreground and group
 * summary notifications, empty ones, OTPs and promos. See [NotificationFilter].
 */
class BankNotificationListenerService : NotificationListenerService() {

    // BuildConfig isn't generated (buildFeatures.buildConfig is off), so check
    // the app's own flag. Release builds log nothing about captures at all.
    private val debuggable: Boolean
        get() = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0

    // Sanitized user-added packages from PREFS_NAME. Null until first loaded;
    // written on the main thread, @Volatile so any reader sees the latest set.
    @Volatile
    private var customPackages: Set<String>? = null

    private var prefsListenerRegistered = false

    // SharedPreferences holds listeners weakly, so keep a strong reference.
    // key == null is sent on clear() (Android 11+).
    private val prefsListener =
        SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key == null || key == KEY_CUSTOM_PACKAGES) reloadCustomPackages()
        }

    override fun onListenerConnected() {
        super.onListenerConnected()
        registerPrefsListener()
        reloadCustomPackages()
        if (debuggable) Log.d(TAG, "Notification listener connected")
    }

    override fun onListenerDisconnected() {
        unregisterPrefsListener()
        super.onListenerDisconnected()
        if (debuggable) Log.d(TAG, "Notification listener disconnected")
    }

    override fun onDestroy() {
        unregisterPrefsListener()
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val pkg = sbn.packageName ?: return
        // Defaults first; then the cached custom set. No prefs read here.
        if (!NotificationFilter.isAllowedPackage(pkg) && !isCustomAllowed(pkg)) return

        val notification = sbn.notification ?: return
        val flags = notification.flags
        if ((flags and Notification.FLAG_ONGOING_EVENT) != 0) return
        if ((flags and Notification.FLAG_FOREGROUND_SERVICE) != 0) return
        if ((flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val shortText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString().orEmpty()
        // Big text is the expanded body; the short text is often a truncation of it.
        val text = bigText.ifBlank { shortText }.trim()
        if (text.isEmpty()) return

        if (NotificationFilter.isOtp(title, text)) return
        if (NotificationFilter.isPromo(title, text)) return

        val captured = CapturedNotification(
            packageName = pkg,
            title = title.trim(),
            text = text,
            postTime = sbn.postTime,
        )

        // Bank notifications carry balances and account details, and even the
        // package name reveals which banks the user has: debug builds only.
        if (debuggable) {
            Log.d(TAG, "Captured ${captured.packageName}: ${captured.title} | ${captured.text}")
        }

        NotificationRelay.publish(captured)
    }

    /**
     * True when [pkg] is in the cached user-added set. The set is loaded in
     * onListenerConnected (or lazily here if a notification arrives first)
     * and refreshed by [prefsListener], so no prefs are read per notification.
     */
    private fun isCustomAllowed(pkg: String): Boolean {
        val custom = customPackages ?: reloadCustomPackages()
        return pkg in custom
    }

    /** Reads and sanitizes [KEY_CUSTOM_PACKAGES]; on failure caches an empty set. */
    private fun reloadCustomPackages(): Set<String> {
        val custom = try {
            val raw = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getStringSet(KEY_CUSTOM_PACKAGES, emptySet())
            // sanitizeCustomPackages copies; the returned StringSet is never mutated.
            NotificationFilter.sanitizeCustomPackages(raw, packageName)
        } catch (e: Exception) {
            if (debuggable) Log.w(TAG, "Could not read custom packages", e)
            emptySet()
        }
        customPackages = custom
        return custom
    }

    private fun registerPrefsListener() {
        if (prefsListenerRegistered) return
        try {
            getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .registerOnSharedPreferenceChangeListener(prefsListener)
            prefsListenerRegistered = true
        } catch (e: Exception) {
            if (debuggable) Log.w(TAG, "Could not watch custom packages", e)
        }
    }

    private fun unregisterPrefsListener() {
        if (!prefsListenerRegistered) return
        prefsListenerRegistered = false
        try {
            getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .unregisterOnSharedPreferenceChangeListener(prefsListener)
        } catch (e: Exception) {
            if (debuggable) Log.w(TAG, "Could not unwatch custom packages", e)
        }
    }

    companion object {
        private const val TAG = "MONManNotifListener"

        /**
         * Native SharedPreferences file (Context.MODE_PRIVATE) holding the
         * user-added notification packages. Deliberately separate from
         * Flutter's "FlutterSharedPreferences" file, so plugin key prefixes
         * and backup JSON are unaffected.
         */
        const val PREFS_NAME = "monman_notification_prefs"

        /**
         * String-set key in [PREFS_NAME]: Android application IDs (for example
         * "com.example.bank") whose notifications are read in addition to the
         * built-in defaults. Writers ([NotificationMethods]) should store the
         * whole set with putStringSet on a fresh HashSet. Readers trim entries,
         * drop blanks and invalid IDs and MONMan's own ID; case is preserved.
         * Changes are picked up live by the running listener (it caches the
         * set and refreshes it via an OnSharedPreferenceChangeListener), as
         * long as writers use this same in-process SharedPreferences file.
         */
        const val KEY_CUSTOM_PACKAGES = "custom_notification_packages"
    }
}

/** A notification that passed [NotificationFilter], ready to hand to the parser. */
internal data class CapturedNotification(
    val packageName: String,
    val title: String,
    val text: String,
    val postTime: Long,
)

/**
 * Pure filtering rules for [BankNotificationListenerService], kept free of
 * Android types so they can be unit-tested and reused.
 */
internal object NotificationFilter {

    /**
     * Indonesian bank and e-wallet apps whose notifications are read. Every ID
     * was checked against its play.google.com/store/apps/details?id= listing.
     */
    val DEFAULT_PACKAGES: Set<String> = setOf(
        "src.com.bni",                       // BNI Mobile Banking (legacy, being replaced by wondr)
        "id.bni.wondr",                      // wondr by BNI
        "com.jago.digitalBanking",           // Bank Jago / Jago Syariah
        "id.co.bankbkemobile.digitalbank",   // SeaBank Indonesia
        "com.bcadigital.blu",                // blu by BCA Digital
        "id.co.bankfama.android",            // Superbank
        "id.aladinbank.mobile",              // Aladin: Bank Syariah Digital
        "com.bca",                           // BCA mobile (m-BCA)
        "com.bca.mybca.omni.android",        // myBCA
        "id.bmri.livin",                     // Livin' by Mandiri
        "id.co.bri.brimo",                   // BRImo (BRI)
        "com.gojek.app",                     // Gojek (GoPay inside the super app)
        "com.gojek.gopay",                   // GoPay standalone app
        "id.dana",                           // DANA
        "com.shopee.id",                     // Shopee Indonesia (ShopeePay inside the shop app)
        "com.shopeepay.id",                  // ShopeePay standalone app
        "ovo.id",                            // OVO
        "com.telkom.mwallet",                // LinkAja / LinkAja Syariah
    )

    /** True when [packageName] is a default package or in the sanitized [custom] set. */
    fun isAllowedPackage(packageName: String?, custom: Set<String> = emptySet()): Boolean =
        packageName != null && (packageName in DEFAULT_PACKAGES || packageName in custom)

    // Android application ID: two or more dot-separated segments, each
    // starting with a letter.
    private val PACKAGE_ID = Regex("^[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)+$")

    /**
     * Cleans user-added IDs read from SharedPreferences: trims, drops blank
     * and malformed entries and [selfPackage]. Case is kept, because package
     * IDs are case-sensitive ("com.jago.digitalBanking"). Returns a new set and
     * never mutates [raw].
     */
    fun sanitizeCustomPackages(raw: Set<String>?, selfPackage: String): Set<String> {
        if (raw.isNullOrEmpty()) return emptySet()
        return raw.asSequence()
            .map { it.trim() }
            .filter { it.isNotEmpty() && it != selfPackage && PACKAGE_ID.matches(it) }
            .toSet()
    }

    private val IC = setOf(RegexOption.IGNORE_CASE)

    // Terms that only ever appear in one-time-code messages. Always OTP, even
    // when an amount is present ("Kode OTP 123456 untuk transfer Rp50.000").
    private val OTP_STRONG = Regex(
        "\\botp\\b" +
            "|\\bkode\\s+(verifikasi|aktivasi|otp|rahasia|keamanan)\\b" +
            "|\\b(verification|security|activation)\\s+code\\b" +
            "|\\bone[\\s-]?time\\s+(password|pin|code)\\b" +
            "|\\b(kode|code)\\s+token\\b",
        IC,
    )

    // Warning phrases that OTP messages carry but a few banks also append to
    // ordinary notices. `\bpin\b` needs a word boundary on both sides, so
    // "pinjaman" or "pinjol" never match.
    private val OTP_WARNING = Regex(
        "\\bjangan\\s+(berikan|bagikan|beritahu|beritahukan|sebarkan)\\b" +
            "|\\brahasiakan\\b" +
            "|\\bpin\\b",
        IC,
    )

    private val TOKEN = Regex("\\btoken\\b", IC)

    // PLN prepaid electricity receipts call the 20-digit meter code a "token".
    private val PLN_CONTEXT = Regex("\\b(pln|listrik|kwh|meter)\\b", IC)

    // A standalone 4–8 digit code. Excluded: part of a longer number, a
    // grouped amount (Rp50.000), a date or time (12/05/2024, 2024-05-12), an
    // amount after Rp/Rp./Rp. /IDR (Rp50000, Rp. 50000), masked digits
    // (****1234, xxxx1234, 1234****), a bare year (19xx/20xx) and labelled
    // references (No Ref 12345678, referensi:, trx id, no/ID transaksi).
    // A trailing sentence dot is allowed ("Kode 482913."). Every lookbehind
    // is fixed-length, as Java's regex engine requires.
    private const val CODE_DIGITS_REST =
        "(?<!rp)(?<!rp\\s)(?<!rp\\.)(?<!rp\\.\\s)(?<!idr)(?<!idr\\s)" +
            "(?<!ref\\s)(?<!ref:)(?<!ref:\\s)(?<!ref\\.\\s)" +
            "(?<!referensi\\s)(?<!referensi:\\s)" +
            "(?<!trx\\sid\\s)(?<!trx\\sid:\\s)" +
            "(?<!transaksi\\s)(?<!transaksi:\\s)" +
            "(?!(?:19|20)\\d{2}(?!\\d))" +
            "\\d{4,8}(?!\\d)(?![.,/:-]\\d)(?![*x])"

    private const val CODE_DIGITS = "(?<![\\d.,/:*x-])" + CODE_DIGITS_REST

    // Same as CODE_DIGITS but a preceding ':' is allowed. Used only right
    // after "kode"/"code" (and its optional colon), so "Kode:482913" and
    // "code:1234" match while times (12:30) and "ref:1234" stay excluded.
    private const val CODE_DIGITS_AFTER_KEYWORD = "(?<![\\d.,/*x-])" + CODE_DIGITS_REST

    private val NUMERIC_CODE = Regex(CODE_DIGITS, IC)

    // A code tied to the word "kode"/"code": "Kode 482913", "kode Anda:
    // 482913" (up to three words between, none of them a receipt label such
    // as "bayar" or "ref"), "482913 adalah kode ...", "482913 is your ...".
    private val CODE_NEAR_KEYWORD = Regex(
        "\\b(?:kode|code)\\b" +
            "(?:\\s+(?!ref|transaksi|trx|bayar|pembayaran|booking|billing|promo|voucher)\\p{L}+){0,3}" +
            "\\s*:?\\s*" + CODE_DIGITS_AFTER_KEYWORD +
            "|" + CODE_DIGITS + "\\s+(?:adalah|merupakan|ialah)\\s+(?:kode|code)\\b" +
            "|" + CODE_DIGITS + "\\s+is\\s+your\\b",
        IC,
    )

    /**
     * True for one-time codes and verification messages.
     *
     * - [OTP_STRONG] terms (otp, kode verifikasi/aktivasi, verification code,
     *   one time password, kode token) always mean OTP.
     * - [OTP_WARNING] terms (jangan berikan/bagikan, rahasiakan, pin) mean OTP
     *   only when a 4–8 digit code sits next to "kode"/"code" ("Kode 482913",
     *   "482913 adalah kode", "is your") or when the text doesn't look like a
     *   transaction. So a receipt with a "jangan berikan PIN" footer is kept
     *   even if it also has a year, masked account digits, a reference number
     *   or an Rp amount.
     * - "token" alone is not OTP: PLN token purchase receipts ("Token Listrik
     *   PLN Rp100.000 berhasil. Token: 1234 5678 ...") are real spending. It
     *   counts only as "kode token" (above) or next to a 4–8 digit code with no
     *   PLN/listrik/kWh context.
     */
    fun isOtp(title: String, text: String): Boolean {
        val all = "$title\n$text"
        if (OTP_STRONG.containsMatchIn(all)) return true
        val hasCode = NUMERIC_CODE.containsMatchIn(all)
        if (OTP_WARNING.containsMatchIn(all) &&
            (CODE_NEAR_KEYWORD.containsMatchIn(all) || !looksLikeTransaction(all))
        ) {
            return true
        }
        return TOKEN.containsMatchIn(all) && hasCode && !PLN_CONTEXT.containsMatchIn(all)
    }

    // "promo" also catches "promosi". A bare "cashback" is not promo (real
    // cashback gets credited), only the "cashback up to ..." advert form is.
    private val PROMO = Regex(
        "\\bpromo\\w*" +
            "|\\bdiskon\\b" +
            "|\\bcashback\\s+(s\\.?\\s?d\\.?|hingga|sampai|up\\s*to)" +
            "|\\bvoucher\\b" +
            "|\\bgratis\\s+ongkir\\b" +
            "|\\bflash\\s*sale\\b" +
            "|\\bkupon\\b" +
            "|\\bpenawaran\\b" +
            "|\\bdapatkan\\b" +
            "|\\bburuan\\b" +
            "|\\bhanya\\s+hari\\s+ini\\b" +
            "|\\bspesial\\b" +
            "|\\bhemat\\b",
        IC,
    )

    /** True for marketing: promo keywords without a strong transaction signal. */
    fun isPromo(title: String, text: String): Boolean {
        val all = "$title\n$text"
        return PROMO.containsMatchIn(all) && !looksLikeTransaction(all)
    }

    private val AMOUNT = Regex("(?:\\brp\\.?\\s?|\\bidr\\s?)\\d[\\d.,]*", IC)

    // Amounts that advertise rather than record: "cashback s.d Rp50.000",
    // "min. belanja Rp100.000". Removed before looking for a real amount.
    private val ADVERTISED_AMOUNT = Regex(
        "\\b(s\\.?\\s?d\\.?|hingga|sampai|up\\s*to|mulai(\\s+dari)?|min\\.?|minimal|" +
            "maks\\.?|maksimal|belanja)\\s*(rp\\.?\\s?|idr\\s?)\\d[\\d.,]*",
        IC,
    )

    // "terima" but not "terima kasih", which promos use too.
    private val TRANSACTION_WORD = Regex(
        "\\b(berhasil|sukses|transfer|pembayaran|dibayar|diterima|masuk|keluar|" +
            "debit|kredit|top[\\s-]?up|terima(?!\\s+kasih)|menerima|kirim|dikirim|" +
            "mengirim|tarik\\s+tunai|pembelian)\\b",
        IC,
    )

    /** True when the text has a recorded amount (Rp/IDR) and a transaction word. */
    fun looksLikeTransaction(text: String): Boolean {
        val stripped = ADVERTISED_AMOUNT.replace(text, " ")
        return AMOUNT.containsMatchIn(stripped) && TRANSACTION_WORD.containsMatchIn(stripped)
    }
}
