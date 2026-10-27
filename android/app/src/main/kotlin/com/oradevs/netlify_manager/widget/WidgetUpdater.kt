package com.oradevs.netlify_manager.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.SystemClock
import android.text.format.DateFormat
import android.text.format.DateUtils
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import com.oradevs.netlify_manager.MainActivity
import com.oradevs.netlify_manager.R
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.Future
import java.util.concurrent.TimeUnit

/** Fetches widget data and renders both widget kinds. */
object WidgetUpdater {
    private const val TAG = "NetlifyWidget"

    const val ACTION_REFRESH = "com.oradevs.netlify_manager.widget.REFRESH"
    const val ACTION_OPEN_SITE = "com.oradevs.netlify_manager.OPEN_SITE"
    const val EXTRA_SITE_ID = "site_id"
    const val EXTRA_SITE_NAME = "site_name"

    /** Sites an overview widget can track (one API call each per refresh). */
    const val MAX_OVERVIEW_SITES = 8

    /** While any widget shows a running build, refresh again after this. */
    private const val BUILDING_REFRESH_MS = 60_000L

    enum class Kind { STATUS, OVERVIEW }

    // Refreshes run one at a time; their per-site fetches run in parallel on
    // a separate pool so the coordinator never waits on its own threads.
    private val coordinator: ExecutorService = Executors.newSingleThreadExecutor()
    private val fetchPool: ExecutorService = Executors.newFixedThreadPool(4)

    fun kindOf(ctx: Context, widgetId: Int): Kind? {
        val provider = AppWidgetManager.getInstance(ctx).getAppWidgetInfo(widgetId)?.provider
        return when (provider?.className) {
            SiteStatusWidget::class.java.name -> Kind.STATUS
            SitesOverviewWidget::class.java.name -> Kind.OVERVIEW
            else -> null
        }
    }

    fun allWidgetIds(ctx: Context): List<Int> {
        val mgr = AppWidgetManager.getInstance(ctx)
        return listOf(SiteStatusWidget::class.java, SitesOverviewWidget::class.java).flatMap {
            mgr.getAppWidgetIds(ComponentName(ctx, it)).toList()
        }
    }

    /**
     * Fetches fresh data for [ids] (all widgets when null), redrawing each
     * widget with a spinner first. [onDone] runs on a background thread once
     * every widget is redrawn — used to finish a receiver's goAsync().
     */
    fun refresh(ctx: Context, ids: IntArray? = null, onDone: () -> Unit = {}) {
        val app = ctx.applicationContext
        coordinator.execute {
            try {
                refreshBlocking(app, ids?.toList() ?: allWidgetIds(app))
            } catch (e: Exception) {
                Log.w(TAG, "refresh failed", e)
            } finally {
                onDone()
            }
        }
    }

    private fun refreshBlocking(ctx: Context, ids: List<Int>) {
        if (ids.isEmpty()) return
        ids.forEach { render(ctx, it, loading = true) }

        val token = WidgetStore.readToken(ctx)
        if (token == null) {
            ids.forEach { render(ctx, it) }
            return
        }

        // Each site is fetched once even if several widgets show it.
        val sitesById = LinkedHashMap<String, SiteRef>()
        val widgetSites = ids.associateWith { id ->
            val sites = WidgetStore.readSites(ctx, id)
            val limited = if (kindOf(ctx, id) == Kind.OVERVIEW) {
                sites.take(MAX_OVERVIEW_SITES)
            } else {
                sites.take(1)
            }
            limited.forEach { sitesById.putIfAbsent(it.id, it) }
            limited
        }
        val fetches: Map<String, Future<Result<DeployInfo?>>> = sitesById.mapValues { (id, _) ->
            fetchPool.submit<Result<DeployInfo?>> { runCatching { NetlifyApi.latestDeploy(token, id) } }
        }
        val results = fetches.mapValues { (_, f) ->
            try {
                f.get(20, TimeUnit.SECONDS)
            } catch (e: Exception) {
                Result.failure(e)
            }
        }

        val now = System.currentTimeMillis()
        var anyBuilding = false
        for ((id, sites) in widgetSites) {
            if (sites.isEmpty()) {
                render(ctx, id)
                continue
            }
            val previous = WidgetStore.readSnapshot(ctx, id)
            val statuses = sites.map { site ->
                val result = results[site.id] ?: Result.failure(IllegalStateException())
                result.fold(
                    onSuccess = { SiteStatus(site, it, null) },
                    onFailure = { e ->
                        // Keep showing the last known deploy, flagged as stale.
                        val last = previous?.statuses?.firstOrNull { it.site.id == site.id }?.deploy
                        SiteStatus(site, last, NetlifyApi.describe(e))
                    },
                )
            }
            if (statuses.any { it.deploy?.kind == DeployInfo.Kind.BUILDING }) anyBuilding = true
            // Only advance "checked at" when at least one site was fetched.
            val fetchedAt = if (statuses.any { it.error == null }) now else previous?.fetchedAtMs ?: now
            WidgetStore.saveSnapshot(ctx, id, WidgetSnapshot(statuses, fetchedAt))
            render(ctx, id)
        }
        if (anyBuilding) scheduleFollowUp(ctx)
    }

    /** Inexact one-shot alarm (no exact-alarm permission) to track a running build. */
    private fun scheduleFollowUp(ctx: Context) {
        val am = ctx.getSystemService(AlarmManager::class.java) ?: return
        val intent = Intent(ctx, SiteStatusWidget::class.java).setAction(ACTION_REFRESH)
        val pi = PendingIntent.getBroadcast(
            ctx,
            REQUEST_FOLLOW_UP,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        am.set(AlarmManager.ELAPSED_REALTIME, SystemClock.elapsedRealtime() + BUILDING_REFRESH_MS, pi)
    }

    // ── Rendering ────────────────────────────────────────────────────────

    /** Redraws a widget from stored data (no network). */
    fun render(ctx: Context, widgetId: Int, loading: Boolean = false) {
        val mgr = AppWidgetManager.getInstance(ctx)
        when (kindOf(ctx, widgetId)) {
            Kind.STATUS -> mgr.updateAppWidget(widgetId, statusViews(ctx, widgetId, loading))
            Kind.OVERVIEW -> {
                mgr.updateAppWidget(widgetId, overviewViews(ctx, widgetId, loading))
                @Suppress("DEPRECATION")
                mgr.notifyAppWidgetViewDataChanged(widgetId, R.id.widget_list)
            }
            null -> Unit
        }
    }

    private fun statusViews(ctx: Context, id: Int, loading: Boolean): RemoteViews {
        val v = RemoteViews(ctx.packageName, R.layout.widget_site_status)
        val token = WidgetStore.readToken(ctx)
        val site = WidgetStore.readSites(ctx, id).firstOrNull()
        bindHeader(ctx, v, id, Kind.STATUS, loading, signedIn = token != null)

        fun message(text: String, click: PendingIntent) {
            v.setViewVisibility(R.id.widget_body, View.GONE)
            v.setViewVisibility(R.id.widget_message, View.VISIBLE)
            v.setTextViewText(R.id.widget_message, text)
            v.setOnClickPendingIntent(R.id.widget_root, click)
        }

        v.setTextViewText(R.id.widget_title, site?.name ?: "Netlify Manager")
        when {
            token == null -> message("Sign in to Netlify Manager to monitor your sites", openAppIntent(ctx, id, null))
            site == null -> message("Tap to choose a site", configureIntent(ctx, id))
            else -> {
                v.setOnClickPendingIntent(R.id.widget_root, openAppIntent(ctx, id, site))
                val snapshot = WidgetStore.readSnapshot(ctx, id)
                val status = snapshot?.statuses?.firstOrNull { it.site.id == site.id }
                val deploy = status?.deploy
                when {
                    snapshot == null -> message("Loading…", openAppIntent(ctx, id, site))
                    deploy == null && status?.error != null ->
                        message("Couldn't load status · ${status.error}", refreshIntent(ctx, id, Kind.STATUS))
                    deploy == null -> message("No deploys yet", openAppIntent(ctx, id, site))
                    else -> {
                        v.setViewVisibility(R.id.widget_message, View.GONE)
                        v.setViewVisibility(R.id.widget_body, View.VISIBLE)
                        v.setTextViewText(R.id.widget_status, deploy.label)
                        v.setTextColor(R.id.widget_status, colorFor(deploy.kind))
                        v.setInt(R.id.widget_status, "setBackgroundResource", pillFor(deploy.kind))
                        v.setInt(R.id.widget_dot, "setColorFilter", colorFor(deploy.kind))
                        v.setTextViewText(
                            R.id.widget_deploy_title,
                            deploy.errorMessage?.takeIf { deploy.kind == DeployInfo.Kind.FAILED }
                                ?: deploy.title ?: "Deploy",
                        )
                        v.setTextViewText(R.id.widget_meta, metaLine(ctx, deploy))
                        v.setTextViewText(R.id.widget_footer, footerLine(ctx, snapshot, status.error))
                    }
                }
            }
        }
        return v
    }

    private fun overviewViews(ctx: Context, id: Int, loading: Boolean): RemoteViews {
        val v = RemoteViews(ctx.packageName, R.layout.widget_sites_overview)
        val token = WidgetStore.readToken(ctx)
        val sites = WidgetStore.readSites(ctx, id)
        val snapshot = WidgetStore.readSnapshot(ctx, id)
        bindHeader(ctx, v, id, Kind.OVERVIEW, loading, signedIn = token != null)

        val adapter = Intent(ctx, OverviewListService::class.java)
            .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            .setData(Uri.parse("netlify-widget://overview/$id"))
        @Suppress("DEPRECATION")
        v.setRemoteAdapter(R.id.widget_list, adapter)
        v.setEmptyView(R.id.widget_list, R.id.widget_message)
        v.setPendingIntentTemplate(R.id.widget_list, openAppTemplate(ctx, id))

        val statuses = snapshot?.statuses.orEmpty()
        val building = statuses.count { it.deploy?.kind == DeployInfo.Kind.BUILDING }
        val failed = statuses.count { it.deploy?.kind == DeployInfo.Kind.FAILED }
        v.setTextViewText(
            R.id.widget_title,
            if (sites.isEmpty()) "Sites overview" else "${sites.size} site${if (sites.size == 1) "" else "s"}",
        )
        v.setTextViewText(
            R.id.widget_footer,
            when {
                snapshot == null -> ""
                else -> listOfNotNull(
                    building.takeIf { it > 0 }?.let { "$it building" },
                    failed.takeIf { it > 0 }?.let { "$it failed" },
                    footerLine(ctx, snapshot, statuses.firstNotNullOfOrNull { it.error }),
                ).joinToString(" · ")
            },
        )
        when {
            token == null -> {
                v.setTextViewText(R.id.widget_message, "Sign in to Netlify Manager to monitor your sites")
                v.setOnClickPendingIntent(R.id.widget_message, openAppIntent(ctx, id, null))
            }
            sites.isEmpty() -> {
                v.setTextViewText(R.id.widget_message, "Tap to choose sites")
                v.setOnClickPendingIntent(R.id.widget_message, configureIntent(ctx, id))
            }
            else -> {
                v.setTextViewText(R.id.widget_message, "Loading…")
                v.setOnClickPendingIntent(R.id.widget_message, openAppIntent(ctx, id, null))
            }
        }
        return v
    }

    private fun bindHeader(
        ctx: Context,
        v: RemoteViews,
        id: Int,
        kind: Kind,
        loading: Boolean,
        signedIn: Boolean,
    ) {
        v.setViewVisibility(R.id.widget_progress, if (loading) View.VISIBLE else View.GONE)
        v.setViewVisibility(R.id.widget_refresh, if (loading || !signedIn) View.GONE else View.VISIBLE)
        v.setViewVisibility(R.id.widget_configure, if (signedIn) View.VISIBLE else View.GONE)
        v.setOnClickPendingIntent(R.id.widget_refresh, refreshIntent(ctx, id, kind))
        v.setOnClickPendingIntent(R.id.widget_configure, configureIntent(ctx, id))
    }

    // ── Formatting ───────────────────────────────────────────────────────

    fun colorFor(kind: DeployInfo.Kind): Int = when (kind) {
        DeployInfo.Kind.READY -> 0xFF66BB6A.toInt()
        DeployInfo.Kind.BUILDING -> 0xFFFFA726.toInt()
        DeployInfo.Kind.FAILED -> 0xFFFF6B6B.toInt()
        DeployInfo.Kind.CANCELLED, DeployInfo.Kind.OTHER -> 0xFF9E9EA8.toInt()
    }

    private fun pillFor(kind: DeployInfo.Kind): Int = when (kind) {
        DeployInfo.Kind.READY -> R.drawable.widget_pill_ready
        DeployInfo.Kind.BUILDING -> R.drawable.widget_pill_building
        DeployInfo.Kind.FAILED -> R.drawable.widget_pill_failed
        DeployInfo.Kind.CANCELLED, DeployInfo.Kind.OTHER -> R.drawable.widget_pill_neutral
    }

    /** "main · Oct 27, 10:42 · 42s" */
    fun metaLine(ctx: Context, d: DeployInfo): String = listOfNotNull(
        d.branch ?: d.context,
        d.createdAtMs?.let { formatWhen(ctx, it) },
        d.deployTimeSec?.takeIf { it > 0 }?.let { formatDuration(it) },
    ).joinToString(" · ")

    private fun footerLine(ctx: Context, snapshot: WidgetSnapshot, error: String?): String {
        val checked = "Checked ${DateFormat.getTimeFormat(ctx).format(snapshot.fetchedAtMs)}"
        return if (error != null) "$error · $checked" else checked
    }

    private fun formatWhen(ctx: Context, ms: Long): String =
        if (DateUtils.isToday(ms)) {
            DateFormat.getTimeFormat(ctx).format(ms)
        } else {
            DateUtils.formatDateTime(
                ctx,
                ms,
                DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_ABBREV_MONTH or DateUtils.FORMAT_SHOW_TIME,
            )
        }

    private fun formatDuration(sec: Int): String =
        if (sec < 60) "${sec}s" else "${sec / 60}m ${sec % 60}s"

    // ── Intents ──────────────────────────────────────────────────────────

    private const val REQUEST_FOLLOW_UP = 1
    private fun requestCode(id: Int, slot: Int) = id * 8 + slot

    fun openAppIntent(ctx: Context, id: Int, site: SiteRef?): PendingIntent {
        val intent = Intent(ctx, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (site != null) {
            intent.setAction(ACTION_OPEN_SITE)
                .putExtra(EXTRA_SITE_ID, site.id)
                .putExtra(EXTRA_SITE_NAME, site.name)
        }
        return PendingIntent.getActivity(
            ctx,
            requestCode(id, 2),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** List-item template; each row fills in its site extras. */
    private fun openAppTemplate(ctx: Context, id: Int): PendingIntent {
        val intent = Intent(ctx, MainActivity::class.java)
            .setAction(ACTION_OPEN_SITE)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            ctx,
            requestCode(id, 3),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
        )
    }

    fun configureIntent(ctx: Context, id: Int): PendingIntent {
        val intent = Intent(ctx, WidgetConfigActivity::class.java)
            .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            .setData(Uri.parse("netlify-widget://configure/$id"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return PendingIntent.getActivity(
            ctx,
            requestCode(id, 4),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun refreshIntent(ctx: Context, id: Int, kind: Kind): PendingIntent {
        val cls = if (kind == Kind.STATUS) SiteStatusWidget::class.java else SitesOverviewWidget::class.java
        val intent = Intent(ctx, cls)
            .setAction(ACTION_REFRESH)
            .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
        return PendingIntent.getBroadcast(
            ctx,
            requestCode(id, 5),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
