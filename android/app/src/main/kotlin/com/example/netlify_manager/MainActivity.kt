package com.oradevs.netlify_manager

import android.Manifest
import android.app.ActivityOptions
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import com.oradevs.netlify_manager.notifications.AppNotifier
import com.oradevs.netlify_manager.notifications.AppVisibility
import com.oradevs.netlify_manager.notifications.NotificationChecker
import com.oradevs.netlify_manager.notifications.NotificationStore
import com.oradevs.netlify_manager.notifications.NotificationTypes
import com.oradevs.netlify_manager.widget.SiteStatusWidget
import com.oradevs.netlify_manager.widget.SitesOverviewWidget
import com.oradevs.netlify_manager.widget.WidgetConfigActivity
import com.oradevs.netlify_manager.widget.WidgetStore
import com.oradevs.netlify_manager.widget.WidgetUpdater
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null
    private var notificationChannel: MethodChannel? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val background = Executors.newSingleThreadExecutor()

    /** Site to open from a widget tap, held until Dart asks for it. */
    private var pendingSite: Map<String, String>? = null

    /** Notification tap waiting for Dart to ask for it (cold start). */
    private var pendingOpen: Map<String, Any?>? = null
    private var permissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingSite = siteFrom(intent)
        pendingOpen = notificationOpenFrom(intent)
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler(::onWidgetCall)
        }
        notificationChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIFICATION_CHANNEL).apply {
            setMethodCallHandler(::onNotificationCall)
        }
        NotificationStore.onInboxChanged = {
            mainHandler.post { notificationChannel?.invokeMethod("inboxChanged", null) }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        NotificationStore.onInboxChanged = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        super.onResume()
        AppVisibility.isVisible = true
    }

    override fun onPause() {
        AppVisibility.isVisible = false
        super.onPause()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        notificationOpenFrom(intent)?.let { open ->
            val channel = notificationChannel
            if (channel == null) pendingOpen = open else channel.invokeMethod("openNotification", open)
            return
        }
        val site = siteFrom(intent) ?: return
        val channel = widgetChannel
        if (channel == null) pendingSite = site else channel.invokeMethod("openSite", site)
    }

    private fun notificationOpenFrom(intent: Intent?): Map<String, Any?>? {
        if (intent?.action != AppNotifier.ACTION_OPEN) return null
        val item = intent.getStringExtra(AppNotifier.EXTRA_ITEM_ID)?.let { NotificationStore.find(this, it) }
        return mapOf("item" to item?.toMap(), "action" to intent.getStringExtra(AppNotifier.EXTRA_ACTION))
    }

    private fun onNotificationCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "configure" -> {
                NotificationStore.saveConfig(this, call.argument<String>("config")!!)
                NotificationChecker.schedule(this)
                result.success(null)
            }
            "list" -> result.success(
                NotificationStore.readItems(this).filter { it.inApp }.map { it.toMap() },
            )
            "markRead" -> {
                val id = call.argument<String>("id")
                if (id == null) {
                    NotificationStore.readItems(this).filter { !it.read }.forEach { AppNotifier.cancel(this, it) }
                } else {
                    NotificationStore.find(this, id)?.let { AppNotifier.cancel(this, it) }
                }
                NotificationStore.markRead(this, id)
                result.success(null)
            }
            "delete" -> {
                val id = call.argument<String>("id")
                if (id == null) {
                    AppNotifier.cancelAll(this)
                } else {
                    NotificationStore.find(this, id)?.let { AppNotifier.cancel(this, it) }
                }
                NotificationStore.delete(this, id)
                result.success(null)
            }
            "checkNow" -> background.execute {
                val fresh = runCatching {
                    NotificationChecker.run(applicationContext, appVisible = true)
                }.getOrDefault(emptyList())
                mainHandler.post { result.success(fresh.map { it.toMap() }) }
            }
            "sendTest" -> {
                val type = call.argument<String>("type") ?: NotificationTypes.TEST
                val config = NotificationStore.readConfig(this)
                val item = NotificationChecker.sampleItem(config, type)
                NotificationStore.addItems(this, listOf(item))
                AppNotifier.post(this, item, config?.isPro ?: false, config?.email)
                result.success(null)
            }
            "alertsEnabled" -> result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
            "requestPermission" -> requestNotificationPermission(result)
            "openSystemSettings" -> {
                startActivity(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                )
                result.success(null)
            }
            "takeLaunchOpen" -> {
                result.success(pendingOpen)
                pendingOpen = null
            }
            else -> result.notImplemented()
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        val areEnabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
        if (areEnabled || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(areEnabled)
            return
        }
        permissionResult?.success(false)
        permissionResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_NOTIFICATIONS) return
        permissionResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        permissionResult = null
    }

    private fun siteFrom(intent: Intent?): Map<String, String>? {
        if (intent?.action != WidgetUpdater.ACTION_OPEN_SITE) return null
        val id = intent.getStringExtra(WidgetUpdater.EXTRA_SITE_ID) ?: return null
        return mapOf("id" to id, "name" to (intent.getStringExtra(WidgetUpdater.EXTRA_SITE_NAME) ?: id))
    }

    private fun onWidgetCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setToken" -> {
                val token = call.argument<String>("token")
                WidgetStore.saveToken(this, token)
                if (token == null) {
                    WidgetStore.clearSnapshots(this)
                    NotificationChecker.stop(this)
                    NotificationStore.clear(this)
                    AppNotifier.cancelAll(this)
                } else {
                    NotificationChecker.schedule(this)
                }
                WidgetUpdater.refresh(this)
                result.success(null)
            }
            "refresh" -> {
                WidgetUpdater.refresh(this)
                result.success(null)
            }
            "takeLaunchSite" -> {
                result.success(pendingSite)
                pendingSite = null
            }
            "listWidgets" -> result.success(
                WidgetUpdater.allWidgetIds(this).map { id ->
                    mapOf(
                        "id" to id,
                        "kind" to if (WidgetUpdater.kindOf(this, id) == WidgetUpdater.Kind.OVERVIEW) "overview" else "status",
                        "sites" to WidgetStore.readSites(this, id).map { it.name },
                    )
                },
            )
            "configureWidget" -> {
                val id = call.argument<Int>("id") ?: return result.error("bad_args", "id required", null)
                startActivity(
                    Intent(this, WidgetConfigActivity::class.java)
                        .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id),
                )
                result.success(null)
            }
            "canPinWidgets" -> result.success(
                AppWidgetManager.getInstance(this).isRequestPinAppWidgetSupported,
            )
            "pinWidget" -> {
                val cls = if (call.argument<String>("kind") == "overview") {
                    SitesOverviewWidget::class.java
                } else {
                    SiteStatusWidget::class.java
                }
                val mgr = AppWidgetManager.getInstance(this)
                // Launchers don't run the configure activity for widgets
                // pinned from an app, so open the site picker once it lands.
                // Mutable: the system fills in EXTRA_APPWIDGET_ID. The opt-in
                // is required since Android 14 for the launcher to start it.
                val onPinned = PendingIntent.getActivity(
                    this,
                    REQUEST_PINNED,
                    Intent(this, WidgetConfigActivity::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
                    creatorBackgroundStartOptions(),
                )
                result.success(
                    mgr.isRequestPinAppWidgetSupported &&
                        mgr.requestPinAppWidget(ComponentName(this, cls), null, onPinned),
                )
            }
            else -> result.notImplemented()
        }
    }

    private fun creatorBackgroundStartOptions(): Bundle? {
        val options = ActivityOptions.makeBasic()
        when {
            Build.VERSION.SDK_INT >= 36 -> options.setPendingIntentCreatorBackgroundActivityStartMode(
                ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOW_IF_VISIBLE,
            )
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE ->
                @Suppress("DEPRECATION")
                options.setPendingIntentCreatorBackgroundActivityStartMode(
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED,
                )
            else -> return null
        }
        return options.toBundle()
    }

    companion object {
        private const val CHANNEL = "netlify_manager/home_widget"
        private const val NOTIFICATION_CHANNEL = "netlify_manager/notifications"
        private const val REQUEST_PINNED = 7001
        private const val REQUEST_NOTIFICATIONS = 7002
    }
}
