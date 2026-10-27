package com.oradevs.netlify_manager

import android.app.ActivityOptions
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.os.Bundle
import com.oradevs.netlify_manager.widget.SiteStatusWidget
import com.oradevs.netlify_manager.widget.SitesOverviewWidget
import com.oradevs.netlify_manager.widget.WidgetConfigActivity
import com.oradevs.netlify_manager.widget.WidgetStore
import com.oradevs.netlify_manager.widget.WidgetUpdater
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null

    /** Site to open from a widget tap, held until Dart asks for it. */
    private var pendingSite: Map<String, String>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingSite = siteFrom(intent)
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler(::onWidgetCall)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val site = siteFrom(intent) ?: return
        val channel = widgetChannel
        if (channel == null) pendingSite = site else channel.invokeMethod("openSite", site)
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
                if (token == null) WidgetStore.clearSnapshots(this)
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
        private const val REQUEST_PINNED = 7001
    }
}
