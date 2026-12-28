package com.monman.app

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Hands captured notifications from [BankNotificationListenerService] to
 * Flutter. Both run in the app's process.
 *
 * Captures wait in a bounded queue, in memory only: bank text is never written
 * to disk here, so whatever Dart hasn't taken is lost if Android kills the
 * process. Dart is told something arrived and then takes the queue, so nothing
 * is dropped while no Flutter engine is listening.
 */
internal object NotificationRelay {
    private const val CAPACITY = 100

    private val main = Handler(Looper.getMainLooper())
    private val queue = ArrayDeque<CapturedNotification>()

    // Main thread only.
    private var channel: MethodChannel? = null

    fun attach(channel: MethodChannel) {
        this.channel = channel
    }

    /** No-op when a newer engine has already attached its own channel. */
    fun detach(channel: MethodChannel) {
        if (this.channel === channel) this.channel = null
    }

    fun publish(notification: CapturedNotification) {
        synchronized(queue) {
            if (queue.size >= CAPACITY) queue.removeFirst()
            queue.addLast(notification)
        }
        main.post { channel?.invokeMethod("notificationsAvailable", null) }
    }

    /** Everything waiting, oldest first; the queue is left empty. */
    fun take(): List<Map<String, Any>> = synchronized(queue) {
        val out = queue.map {
            mapOf<String, Any>(
                "packageName" to it.packageName,
                "title" to it.title,
                "text" to it.text,
                "postTime" to it.postTime,
            )
        }
        queue.clear()
        out
    }
}

/**
 * The notification capture methods on the message capture channel (see
 * [SmsChannel]). Dart side:
 * `lib/features/message_capture/notification_bridge.dart`.
 */
internal class NotificationMethods(private val context: Context) {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    private val prefs
        get() = context.getSharedPreferences(
            BankNotificationListenerService.PREFS_NAME,
            Context.MODE_PRIVATE,
        )

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasNotificationAccess" -> result.success(
                NotificationManagerCompat.getEnabledListenerPackages(context)
                    .contains(context.packageName),
            )
            "openNotificationAccessSettings" -> result.success(openSettings())
            "takeNotifications" -> result.success(NotificationRelay.take())
            "customPackages" -> result.success(customPackages().sorted())
            "addCustomPackage" -> {
                val added = NotificationFilter.sanitizeCustomPackages(
                    setOfNotNull(call.argument<String>("packageName")),
                    context.packageName,
                )
                if (added.isEmpty()) {
                    result.error("invalid_package", "Not an app package name", null)
                } else {
                    result.success(save(customPackages() + added))
                }
            }
            "removeCustomPackage" -> {
                val removed = call.argument<String>("packageName")?.trim()
                result.success(save(customPackages().filterTo(HashSet()) { it != removed }))
            }
            "launchableApps" -> worker.execute {
                try {
                    val apps = launchableApps()
                    main.post { result.success(apps) }
                } catch (e: Exception) {
                    main.post { result.error("apps_failed", e.message, null) }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun openSettings(): Boolean = try {
        context.startActivity(
            Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        true
    } catch (e: ActivityNotFoundException) {
        false
    }

    private fun customPackages(): Set<String> = NotificationFilter.sanitizeCustomPackages(
        prefs.getStringSet(BankNotificationListenerService.KEY_CUSTOM_PACKAGES, emptySet()),
        context.packageName,
    )

    /**
     * Stores [packages] and returns them sorted. An empty set removes the key:
     * before Android 11, `clear()` doesn't tell the listener's cache.
     */
    private fun save(packages: Set<String>): List<String> {
        val editor = prefs.edit()
        val key = BankNotificationListenerService.KEY_CUSTOM_PACKAGES
        if (packages.isEmpty()) {
            editor.remove(key)
        } else {
            editor.putStringSet(key, HashSet(packages))
        }
        editor.apply()
        return packages.sorted()
    }

    /** Apps with a launcher icon, MONMan excluded, sorted by name. */
    @Suppress("DEPRECATION")
    private fun launchableApps(): List<Map<String, String>> {
        val pm = context.packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(launcher, 0)
            .distinctBy { it.activityInfo.packageName }
            .filter { it.activityInfo.packageName != context.packageName }
            .map {
                mapOf(
                    "packageName" to it.activityInfo.packageName,
                    "appName" to it.activityInfo.applicationInfo.loadLabel(pm).toString(),
                )
            }
            .sortedBy { it.getValue("appName").lowercase() }
    }
}
