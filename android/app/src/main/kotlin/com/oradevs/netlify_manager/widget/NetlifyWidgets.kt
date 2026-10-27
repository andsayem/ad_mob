package com.oradevs.netlify_manager.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.oradevs.netlify_manager.R

/** Shared refresh / cleanup behaviour of both widget kinds. */
abstract class NetlifyWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        val pending = goAsync()
        WidgetUpdater.refresh(ctx, ids) { pending.finish() }
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        super.onReceive(ctx, intent)
        if (intent.action != WidgetUpdater.ACTION_REFRESH) return
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        val ids = if (id == AppWidgetManager.INVALID_APPWIDGET_ID) null else intArrayOf(id)
        val pending = goAsync()
        WidgetUpdater.refresh(ctx, ids) { pending.finish() }
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle) {
        WidgetUpdater.render(ctx, id)
    }

    override fun onDeleted(ctx: Context, ids: IntArray) {
        ids.forEach { WidgetStore.delete(ctx, it) }
    }
}

/** One site: latest deploy state, title, branch/time/duration. */
class SiteStatusWidget : NetlifyWidgetProvider()

/** Several sites in a scrollable list, one row each. */
class SitesOverviewWidget : NetlifyWidgetProvider()

class OverviewListService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        return OverviewListFactory(applicationContext, id)
    }
}

private class OverviewListFactory(
    private val ctx: Context,
    private val widgetId: Int,
) : RemoteViewsService.RemoteViewsFactory {
    private var rows: List<SiteStatus> = emptyList()

    override fun onCreate() = Unit

    override fun onDataSetChanged() {
        val sites = WidgetStore.readSites(ctx, widgetId).take(WidgetUpdater.MAX_OVERVIEW_SITES)
        val snapshot = WidgetStore.readSnapshot(ctx, widgetId)
        // Without a snapshot the empty view ("Loading…") shows instead.
        rows = if (snapshot == null || WidgetStore.readToken(ctx) == null) {
            emptyList()
        } else {
            sites.map { site ->
                snapshot.statuses.firstOrNull { it.site.id == site.id } ?: SiteStatus(site, null, null)
            }
        }
    }

    override fun onDestroy() {
        rows = emptyList()
    }

    override fun getCount() = rows.size

    override fun getViewAt(position: Int): RemoteViews {
        val row = rows.getOrNull(position)
        val v = RemoteViews(ctx.packageName, R.layout.widget_overview_item)
        if (row == null) return v
        val deploy = row.deploy
        v.setTextViewText(R.id.item_name, row.site.name)
        if (deploy != null) {
            val color = WidgetUpdater.colorFor(deploy.kind)
            v.setTextViewText(R.id.item_status, deploy.label)
            v.setTextColor(R.id.item_status, color)
            v.setInt(R.id.item_dot, "setColorFilter", color)
            v.setTextViewText(R.id.item_meta, WidgetUpdater.metaLine(ctx, deploy))
        } else {
            v.setTextViewText(R.id.item_status, if (row.error != null) "—" else "No deploys")
            v.setTextColor(R.id.item_status, 0xFF9E9EA8.toInt())
            v.setInt(R.id.item_dot, "setColorFilter", 0xFF9E9EA8.toInt())
            v.setTextViewText(R.id.item_meta, row.error ?: "")
        }
        v.setViewVisibility(R.id.item_meta, View.VISIBLE)
        v.setOnClickFillInIntent(
            R.id.item_root,
            Intent()
                .putExtra(WidgetUpdater.EXTRA_SITE_ID, row.site.id)
                .putExtra(WidgetUpdater.EXTRA_SITE_NAME, row.site.name),
        )
        return v
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount() = 1

    override fun getItemId(position: Int) = position.toLong()

    override fun hasStableIds() = false
}
