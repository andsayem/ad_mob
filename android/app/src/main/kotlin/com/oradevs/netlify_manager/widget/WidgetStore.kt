package com.oradevs.netlify_manager.widget

import android.content.Context
import android.content.SharedPreferences
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** A Netlify site a widget is pointed at. */
data class SiteRef(val id: String, val name: String, val url: String?) {
    fun toJson(): JSONObject = JSONObject()
        .put("id", id)
        .put("name", name)
        .put("url", url ?: JSONObject.NULL)

    companion object {
        fun fromJson(o: JSONObject) = SiteRef(
            id = o.getString("id"),
            name = o.optString("name", o.getString("id")),
            url = o.optString("url").takeIf { it.isNotEmpty() && it != "null" },
        )
    }
}

/** The latest deploy of a site, reduced to what a widget shows. */
data class DeployInfo(
    val state: String,
    val title: String?,
    val branch: String?,
    val context: String?,
    val createdAtMs: Long?,
    val deployTimeSec: Int?,
    val errorMessage: String?,
    // Only needed by the notification checks, so not part of the widget snapshot.
    val id: String? = null,
    val locked: Boolean = false,
    val url: String? = null,
) {
    enum class Kind { READY, BUILDING, FAILED, CANCELLED, OTHER }

    val kind: Kind
        get() = when (state) {
            "ready" -> Kind.READY
            "new", "pending_review", "enqueued", "building", "uploading",
            "uploaded", "preparing", "prepared", "processing", "processed" -> Kind.BUILDING
            "error" ->
                if (errorMessage?.contains("cancel", ignoreCase = true) == true) Kind.CANCELLED
                else Kind.FAILED
            "rejected", "retrying", "skipped" -> Kind.CANCELLED
            else -> Kind.OTHER
        }

    val label: String
        get() = when (kind) {
            Kind.READY -> "Published"
            Kind.BUILDING -> if (state == "enqueued" || state == "new") "Queued" else "Building"
            Kind.FAILED -> "Failed"
            Kind.CANCELLED -> if (state == "skipped") "Skipped" else "Cancelled"
            Kind.OTHER -> state.replaceFirstChar { it.uppercase() }
        }

    fun toJson(): JSONObject = JSONObject()
        .put("state", state)
        .put("title", title ?: JSONObject.NULL)
        .put("branch", branch ?: JSONObject.NULL)
        .put("context", context ?: JSONObject.NULL)
        .put("createdAtMs", createdAtMs ?: JSONObject.NULL)
        .put("deployTimeSec", deployTimeSec ?: JSONObject.NULL)
        .put("errorMessage", errorMessage ?: JSONObject.NULL)

    companion object {
        fun fromJson(o: JSONObject) = DeployInfo(
            state = o.getString("state"),
            title = o.optStringOrNull("title"),
            branch = o.optStringOrNull("branch"),
            context = o.optStringOrNull("context"),
            createdAtMs = if (o.isNull("createdAtMs")) null else o.optLong("createdAtMs"),
            deployTimeSec = if (o.isNull("deployTimeSec")) null else o.optInt("deployTimeSec"),
            errorMessage = o.optStringOrNull("errorMessage"),
        )
    }
}

/** Status of one site at the last refresh. [error] set when the fetch failed. */
data class SiteStatus(val site: SiteRef, val deploy: DeployInfo?, val error: String?) {
    fun toJson(): JSONObject = JSONObject()
        .put("site", site.toJson())
        .put("deploy", deploy?.toJson() ?: JSONObject.NULL)
        .put("error", error ?: JSONObject.NULL)

    companion object {
        fun fromJson(o: JSONObject) = SiteStatus(
            site = SiteRef.fromJson(o.getJSONObject("site")),
            deploy = o.optJSONObject("deploy")?.let { DeployInfo.fromJson(it) },
            error = o.optStringOrNull("error"),
        )
    }
}

/** Result of the last refresh of a widget. */
data class WidgetSnapshot(val statuses: List<SiteStatus>, val fetchedAtMs: Long)

internal fun JSONObject.optStringOrNull(key: String): String? =
    if (isNull(key)) null else optString(key).takeIf { it.isNotEmpty() }

/**
 * Persistence for the home-screen widgets: per-widget site selection, the
 * last fetched snapshot, and the Netlify token (encrypted with an Android
 * Keystore key, so it never sits in plain text on disk).
 */
object WidgetStore {
    private const val TAG = "NetlifyWidget"
    private const val PREFS = "netlify_home_widgets"
    private const val KEY_TOKEN = "token"
    private const val KEY_ALIAS = "netlify_widget_token_key"

    private fun prefs(ctx: Context): SharedPreferences =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ── Token ───────────────────────────────────────────────────────────

    fun saveToken(ctx: Context, token: String?) {
        val editor = prefs(ctx).edit()
        if (token.isNullOrEmpty()) {
            editor.remove(KEY_TOKEN)
        } else {
            try {
                editor.putString(KEY_TOKEN, encrypt(token))
            } catch (e: Exception) {
                Log.w(TAG, "token encryption failed", e)
                editor.remove(KEY_TOKEN)
            }
        }
        editor.apply()
    }

    fun readToken(ctx: Context): String? {
        val stored = prefs(ctx).getString(KEY_TOKEN, null) ?: return null
        return try {
            decrypt(stored)
        } catch (e: Exception) {
            Log.w(TAG, "token decryption failed", e)
            null
        }
    }

    private fun secretKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return generator.generateKey()
    }

    private fun encrypt(plain: String): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, secretKey())
        val iv = cipher.iv
        val sealed = cipher.doFinal(plain.toByteArray(Charsets.UTF_8))
        return Base64.encodeToString(iv + sealed, Base64.NO_WRAP)
    }

    private fun decrypt(stored: String): String {
        val bytes = Base64.decode(stored, Base64.NO_WRAP)
        val iv = bytes.copyOfRange(0, 12)
        val sealed = bytes.copyOfRange(12, bytes.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, secretKey(), GCMParameterSpec(128, iv))
        return String(cipher.doFinal(sealed), Charsets.UTF_8)
    }

    // ── Per-widget configuration ────────────────────────────────────────

    fun saveSites(ctx: Context, widgetId: Int, sites: List<SiteRef>) {
        val arr = JSONArray().apply { sites.forEach { put(it.toJson()) } }
        prefs(ctx).edit()
            .putString("sites_$widgetId", arr.toString())
            .remove("snapshot_$widgetId")
            .apply()
    }

    fun readSites(ctx: Context, widgetId: Int): List<SiteRef> {
        val raw = prefs(ctx).getString("sites_$widgetId", null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            List(arr.length()) { SiteRef.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    fun saveSnapshot(ctx: Context, widgetId: Int, snapshot: WidgetSnapshot) {
        val o = JSONObject()
            .put("fetchedAtMs", snapshot.fetchedAtMs)
            .put("statuses", JSONArray().apply { snapshot.statuses.forEach { put(it.toJson()) } })
        prefs(ctx).edit().putString("snapshot_$widgetId", o.toString()).apply()
    }

    fun readSnapshot(ctx: Context, widgetId: Int): WidgetSnapshot? {
        val raw = prefs(ctx).getString("snapshot_$widgetId", null) ?: return null
        return try {
            val o = JSONObject(raw)
            val arr = o.getJSONArray("statuses")
            WidgetSnapshot(
                statuses = List(arr.length()) { SiteStatus.fromJson(arr.getJSONObject(it)) },
                fetchedAtMs = o.getLong("fetchedAtMs"),
            )
        } catch (e: Exception) {
            null
        }
    }

    fun clearSnapshots(ctx: Context) {
        val p = prefs(ctx)
        val editor = p.edit()
        p.all.keys.filter { it.startsWith("snapshot_") }.forEach { editor.remove(it) }
        editor.apply()
    }

    fun delete(ctx: Context, widgetId: Int) {
        prefs(ctx).edit()
            .remove("sites_$widgetId")
            .remove("snapshot_$widgetId")
            .apply()
    }
}
