package com.oradevs.netlify_manager.notifications

import android.content.Context
import android.content.SharedPreferences
import com.oradevs.netlify_manager.widget.DeployInfo
import com.oradevs.netlify_manager.widget.SiteRef
import com.oradevs.netlify_manager.widget.optStringOrNull
import org.json.JSONArray
import org.json.JSONObject

/** One entry in the in-app notification list. */
data class NotificationItem(
    val id: String,
    val type: String,
    val title: String,
    val body: String,
    val siteId: String?,
    val siteName: String?,
    val deployId: String?,
    val url: String?,
    val createdAtMs: Long,
    val read: Boolean,
    /** False for items kept only for the digest, hidden from the list. */
    val inApp: Boolean,
) {
    /** Later updates about the same deploy replace the earlier system notification. */
    val systemId: Int
        get() = "${siteId ?: type}:${deployId ?: type}".hashCode()

    fun toJson(): JSONObject = JSONObject()
        .put("id", id)
        .put("type", type)
        .put("title", title)
        .put("body", body)
        .put("siteId", siteId ?: JSONObject.NULL)
        .put("siteName", siteName ?: JSONObject.NULL)
        .put("deployId", deployId ?: JSONObject.NULL)
        .put("url", url ?: JSONObject.NULL)
        .put("createdAtMs", createdAtMs)
        .put("read", read)
        .put("inApp", inApp)

    fun toMap(): Map<String, Any?> = mapOf(
        "id" to id,
        "type" to type,
        "title" to title,
        "body" to body,
        "siteId" to siteId,
        "siteName" to siteName,
        "deployId" to deployId,
        "url" to url,
        "createdAtMs" to createdAtMs,
        "read" to read,
    )

    companion object {
        fun fromJson(o: JSONObject) = NotificationItem(
            id = o.getString("id"),
            type = o.getString("type"),
            title = o.getString("title"),
            body = o.optString("body"),
            siteId = o.optStringOrNull("siteId"),
            siteName = o.optStringOrNull("siteName"),
            deployId = o.optStringOrNull("deployId"),
            url = o.optStringOrNull("url"),
            createdAtMs = o.getLong("createdAtMs"),
            read = o.optBoolean("read"),
            inApp = o.optBoolean("inApp", true),
        )
    }
}

/**
 * What the background check should do, computed in Dart (which knows the Pro
 * status) so Pro-only choices of a lapsed subscription simply aren't in here.
 */
data class NotificationConfig(
    val isPro: Boolean,
    val inApp: Set<String>,
    val push: Set<String>,
    val digestTypes: Set<String>,
    val sites: List<SiteRef>,
    val intervalMinutes: Long,
    val quietStart: Int?,
    val quietEnd: Int?,
    val digest: String,
    val email: String?,
) {
    val monitoredTypes: Set<String> get() = inApp + push + digestTypes
    val isActive: Boolean get() = sites.isNotEmpty() && monitoredTypes.isNotEmpty()

    companion object {
        private fun strings(arr: JSONArray?): Set<String> =
            if (arr == null) emptySet() else List(arr.length()) { arr.getString(it) }.toSet()

        fun fromJson(raw: String): NotificationConfig {
            val o = JSONObject(raw)
            val sites = o.getJSONArray("sites")
            return NotificationConfig(
                isPro = o.optBoolean("isPro"),
                inApp = strings(o.optJSONArray("inApp")),
                push = strings(o.optJSONArray("push")),
                digestTypes = strings(o.optJSONArray("digestTypes")),
                sites = List(sites.length()) { SiteRef.fromJson(sites.getJSONObject(it)) },
                intervalMinutes = o.optLong("intervalMinutes", 60),
                quietStart = if (o.isNull("quietStart")) null else o.optInt("quietStart"),
                quietEnd = if (o.isNull("quietEnd")) null else o.optInt("quietEnd"),
                digest = o.optString("digest", "off"),
                email = o.optStringOrNull("email"),
            )
        }
    }
}

/** Per-site memory between checks. */
data class SiteState(
    val deploys: Map<String, SeenDeploy>,
    val newestDeployMs: Long?,
    val newestSubmissionMs: Long?,
)

/** Persistence for the notification list, configuration and check state. */
object NotificationStore {
    private const val PREFS = "netlify_notifications"
    private const val KEY_CONFIG = "config"
    private const val KEY_INBOX = "inbox"
    private const val KEY_LAST_DIGEST = "last_digest_ms"
    private const val KEY_QUIET_HELD = "quiet_held"
    private const val KEY_AUTH_ALERTED = "auth_alerted"
    private const val SITE_PREFIX = "site_"

    private const val MAX_ITEMS = 200
    private const val RETENTION_MS = 30L * 24 * 60 * 60 * 1000

    /** Set while the app is running so it can refresh when a check adds items. */
    @Volatile
    var onInboxChanged: (() -> Unit)? = null

    private fun prefs(ctx: Context): SharedPreferences =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ── Configuration ───────────────────────────────────────────────────

    fun saveConfig(ctx: Context, raw: String) {
        val config = NotificationConfig.fromJson(raw)
        val p = prefs(ctx)
        val editor = p.edit().putString(KEY_CONFIG, raw)
        // A site dropped from the list gets a fresh baseline if it comes back,
        // instead of reporting everything that happened in between.
        val watched = config.sites.map { SITE_PREFIX + it.id }.toSet()
        p.all.keys.filter { it.startsWith(SITE_PREFIX) && it !in watched }.forEach { editor.remove(it) }
        editor.apply()
    }

    fun readConfig(ctx: Context): NotificationConfig? {
        val raw = prefs(ctx).getString(KEY_CONFIG, null) ?: return null
        return runCatching { NotificationConfig.fromJson(raw) }.getOrNull()
    }

    // ── Notification list ───────────────────────────────────────────────

    @Synchronized
    fun readItems(ctx: Context): List<NotificationItem> {
        val raw = prefs(ctx).getString(KEY_INBOX, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            List(arr.length()) { NotificationItem.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    @Synchronized
    private fun writeItems(ctx: Context, items: List<NotificationItem>) {
        val arr = JSONArray().apply { items.forEach { put(it.toJson()) } }
        prefs(ctx).edit().putString(KEY_INBOX, arr.toString()).apply()
    }

    @Synchronized
    fun addItems(ctx: Context, added: List<NotificationItem>) {
        if (added.isEmpty()) return
        val cutoff = System.currentTimeMillis() - RETENTION_MS
        val items = (added + readItems(ctx))
            .filter { it.createdAtMs >= cutoff }
            .sortedByDescending { it.createdAtMs }
            .take(MAX_ITEMS)
        writeItems(ctx, items)
        onInboxChanged?.invoke()
    }

    @Synchronized
    fun markRead(ctx: Context, id: String?) {
        writeItems(ctx, readItems(ctx).map { if (id == null || it.id == id) it.copy(read = true) else it })
    }

    @Synchronized
    fun delete(ctx: Context, id: String?) {
        writeItems(ctx, if (id == null) readItems(ctx).filter { !it.inApp } else readItems(ctx).filter { it.id != id })
    }

    fun find(ctx: Context, id: String): NotificationItem? = readItems(ctx).firstOrNull { it.id == id }

    // ── Check state ─────────────────────────────────────────────────────

    fun readSiteState(ctx: Context, siteId: String): SiteState? {
        val raw = prefs(ctx).getString(SITE_PREFIX + siteId, null) ?: return null
        return try {
            val o = JSONObject(raw)
            val deploys = o.getJSONObject("deploys")
            SiteState(
                deploys = deploys.keys().asSequence().associateWith { id ->
                    val d = deploys.getJSONObject(id)
                    SeenDeploy(DeployInfo.Kind.valueOf(d.getString("kind")), d.optBoolean("locked"))
                },
                newestDeployMs = if (o.isNull("newestDeployMs")) null else o.optLong("newestDeployMs"),
                newestSubmissionMs = if (o.isNull("newestSubmissionMs")) null else o.optLong("newestSubmissionMs"),
            )
        } catch (e: Exception) {
            null
        }
    }

    fun saveSiteState(ctx: Context, siteId: String, state: SiteState) {
        val deploys = JSONObject()
        state.deploys.forEach { (id, seen) ->
            deploys.put(id, JSONObject().put("kind", seen.kind.name).put("locked", seen.locked))
        }
        val o = JSONObject()
            .put("deploys", deploys)
            .put("newestDeployMs", state.newestDeployMs ?: JSONObject.NULL)
            .put("newestSubmissionMs", state.newestSubmissionMs ?: JSONObject.NULL)
        prefs(ctx).edit().putString(SITE_PREFIX + siteId, o.toString()).apply()
    }

    /** Updates held back during quiet hours, waiting for the summary after them. */
    fun quietHeld(ctx: Context): Int = prefs(ctx).getInt(KEY_QUIET_HELD, 0)
    fun setQuietHeld(ctx: Context, count: Int) {
        prefs(ctx).edit().putInt(KEY_QUIET_HELD, count).apply()
    }

    fun lastDigestMs(ctx: Context): Long = prefs(ctx).getLong(KEY_LAST_DIGEST, 0)
    fun setLastDigestMs(ctx: Context, ms: Long) {
        prefs(ctx).edit().putLong(KEY_LAST_DIGEST, ms).apply()
    }

    /** Only alert once per expired token rather than on every check. */
    fun authAlerted(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_AUTH_ALERTED, false)
    fun setAuthAlerted(ctx: Context, alerted: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_AUTH_ALERTED, alerted).apply()
    }

    /** Sign-out: everything here belongs to the account that just left. */
    fun clear(ctx: Context) {
        prefs(ctx).edit().clear().apply()
    }
}
