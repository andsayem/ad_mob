package com.oradevs.netlify_manager.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.widget.AbsListView
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.CheckedTextView
import android.widget.ListView
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import com.oradevs.netlify_manager.MainActivity
import com.oradevs.netlify_manager.R
import java.util.concurrent.Executors

/**
 * Picks the site(s) a widget shows. Launched by the launcher when a widget
 * is added, by the widget's gear button, by long-press → reconfigure on
 * Android 12+, and from the app's Settings. Status widgets take one site
 * (tap to choose); overview widgets take up to [WidgetUpdater.MAX_OVERVIEW_SITES].
 */
class WidgetConfigActivity : Activity() {
    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var multi = false
    private var sites: List<SiteRef> = emptyList()

    private lateinit var list: ListView
    private lateinit var progress: ProgressBar
    private lateinit var message: TextView
    private lateinit var primary: Button

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        widgetId = intent?.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        // Backing out of the first configuration cancels adding the widget.
        setResult(RESULT_CANCELED, resultIntent())
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }
        multi = WidgetUpdater.kindOf(this, widgetId) == WidgetUpdater.Kind.OVERVIEW

        setContentView(R.layout.activity_widget_config)
        list = findViewById(R.id.config_list)
        progress = findViewById(R.id.config_progress)
        message = findViewById(R.id.config_message)
        primary = findViewById(R.id.config_primary)
        findViewById<TextView>(R.id.config_title).text =
            if (multi) "Choose sites" else "Choose a site"
        findViewById<TextView>(R.id.config_subtitle).text =
            if (multi) {
                "Pick up to ${WidgetUpdater.MAX_OVERVIEW_SITES} sites to monitor."
            } else {
                "The widget shows this site's latest deploy."
            }
        findViewById<Button>(R.id.config_cancel).setOnClickListener { finish() }

        val token = WidgetStore.readToken(this)
        if (token == null) {
            showMessage("Sign in to Netlify Manager first, then add the widget again.")
            primary.text = "Open app"
            primary.visibility = View.VISIBLE
            primary.setOnClickListener {
                startActivity(Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                finish()
            }
            return
        }
        loadSites(token)
    }

    private fun loadSites(token: String) {
        progress.visibility = View.VISIBLE
        message.visibility = View.GONE
        list.visibility = View.GONE
        primary.visibility = View.GONE
        Executors.newSingleThreadExecutor().execute {
            val result = runCatching { NetlifyApi.listSites(token) }
            runOnUiThread {
                if (isFinishing || isDestroyed) return@runOnUiThread
                progress.visibility = View.GONE
                result.fold(
                    onSuccess = { showSites(it) },
                    onFailure = { e ->
                        showMessage("Couldn't load your sites (${NetlifyApi.describe(e)}).")
                        primary.text = "Retry"
                        primary.visibility = View.VISIBLE
                        primary.setOnClickListener { loadSites(token) }
                    },
                )
            }
        }
    }

    private fun showSites(loaded: List<SiteRef>) {
        sites = loaded
        if (sites.isEmpty()) {
            showMessage("No sites in this Netlify account yet.")
            return
        }
        val current = WidgetStore.readSites(this, widgetId).map { it.id }.toSet()
        list.visibility = View.VISIBLE

        if (!multi) {
            list.choiceMode = AbsListView.CHOICE_MODE_SINGLE
            list.adapter = object : ArrayAdapter<SiteRef>(this, R.layout.item_widget_site, R.id.site_name, sites) {
                override fun getView(position: Int, convertView: View?, parent: ViewGroup): View {
                    val view = super.getView(position, convertView, parent)
                    val site = sites[position]
                    view.findViewById<TextView>(R.id.site_name).text = site.name
                    view.findViewById<TextView>(R.id.site_url).text = site.url ?: site.id
                    view.findViewById<View>(R.id.site_selected).visibility =
                        if (site.id in current) View.VISIBLE else View.INVISIBLE
                    return view
                }
            }
            list.setOnItemClickListener { _, _, position, _ -> save(listOf(sites[position])) }
            return
        }

        list.choiceMode = AbsListView.CHOICE_MODE_MULTIPLE
        list.adapter = object : ArrayAdapter<SiteRef>(this, R.layout.item_widget_site_multi, R.id.site_check, sites) {
            override fun getView(position: Int, convertView: View?, parent: ViewGroup): View {
                val view = super.getView(position, convertView, parent) as CheckedTextView
                view.text = sites[position].name
                return view
            }
        }
        // Keep the current selection, or start with the first few sites.
        val initial = if (current.isEmpty()) {
            sites.indices.take(5).toSet()
        } else {
            sites.indices.filter { sites[it].id in current }.toSet()
        }
        initial.forEach { list.setItemChecked(it, true) }
        list.setOnItemClickListener { _, _, position, _ ->
            if (list.checkedItemCount > WidgetUpdater.MAX_OVERVIEW_SITES) {
                list.setItemChecked(position, false)
                Toast.makeText(
                    this,
                    "Up to ${WidgetUpdater.MAX_OVERVIEW_SITES} sites",
                    Toast.LENGTH_SHORT,
                ).show()
            }
            updateSaveLabel()
        }
        primary.visibility = View.VISIBLE
        primary.setOnClickListener {
            val checked = list.checkedItemPositions
            val chosen = sites.indices.filter { checked.get(it) }.map { sites[it] }
            if (chosen.isEmpty()) {
                Toast.makeText(this, "Pick at least one site", Toast.LENGTH_SHORT).show()
            } else {
                save(chosen)
            }
        }
        updateSaveLabel()
    }

    private fun updateSaveLabel() {
        val n = list.checkedItemCount
        primary.text = if (n == 0) "Save" else "Save ($n)"
    }

    private fun showMessage(text: String) {
        message.text = text
        message.visibility = View.VISIBLE
        list.visibility = View.GONE
    }

    private fun save(chosen: List<SiteRef>) {
        WidgetStore.saveSites(this, widgetId, chosen)
        WidgetUpdater.render(this, widgetId, loading = true)
        WidgetUpdater.refresh(this, intArrayOf(widgetId))
        setResult(RESULT_OK, resultIntent())
        finish()
    }

    private fun resultIntent() = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
}
