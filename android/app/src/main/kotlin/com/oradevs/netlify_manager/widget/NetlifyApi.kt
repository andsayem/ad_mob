package com.oradevs.netlify_manager.widget

import org.json.JSONArray
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

/** Minimal blocking Netlify API client for the widgets. Call off the main thread. */
object NetlifyApi {
    private const val BASE = "https://api.netlify.com/api/v1"
    private const val TIMEOUT_MS = 8_000

    /** The token was rejected — the user has to sign in again. */
    class AuthException : IOException("Not signed in")

    fun listSites(token: String): List<SiteRef> {
        val arr = JSONArray(get(token, "/sites?per_page=100"))
        return List(arr.length()) { i ->
            val o = arr.getJSONObject(i)
            SiteRef(
                id = o.getString("id"),
                name = o.optStringOrNull("name") ?: o.getString("id"),
                url = o.optStringOrNull("ssl_url") ?: o.optStringOrNull("url"),
            )
        }.sortedBy { it.name.lowercase(Locale.ROOT) }
    }

    /** The site's most recent deploy, or null when it has never deployed. */
    fun latestDeploy(token: String, siteId: String): DeployInfo? =
        recentDeploys(token, siteId, 1).firstOrNull()

    /** The site's latest deploys, newest first. */
    fun recentDeploys(token: String, siteId: String, count: Int): List<DeployInfo> {
        val id = URLEncoder.encode(siteId, "UTF-8")
        val arr = JSONArray(get(token, "/sites/$id/deploys?per_page=$count"))
        return List(arr.length()) { i ->
            val o = arr.getJSONObject(i)
            DeployInfo(
                state = o.optStringOrNull("state") ?: "unknown",
                title = o.optStringOrNull("title") ?: o.optStringOrNull("commit_message"),
                branch = o.optStringOrNull("branch"),
                context = o.optStringOrNull("context"),
                createdAtMs = o.optStringOrNull("created_at")?.let(::parseIso),
                deployTimeSec = if (o.isNull("deploy_time")) null else o.optInt("deploy_time"),
                errorMessage = o.optStringOrNull("error_message"),
                id = o.optStringOrNull("id"),
                locked = o.optBoolean("locked"),
                url = o.optStringOrNull("deploy_ssl_url") ?: o.optStringOrNull("ssl_url"),
            )
        }
    }

    data class SubmissionInfo(
        val formName: String?,
        val name: String?,
        val email: String?,
        val createdAtMs: Long?,
    )

    fun recentSubmissions(token: String, siteId: String): List<SubmissionInfo> {
        val id = URLEncoder.encode(siteId, "UTF-8")
        val arr = JSONArray(get(token, "/sites/$id/submissions?per_page=10"))
        return List(arr.length()) { i ->
            val o = arr.getJSONObject(i)
            SubmissionInfo(
                formName = o.optStringOrNull("form_name"),
                name = o.optStringOrNull("name"),
                email = o.optStringOrNull("email"),
                createdAtMs = o.optStringOrNull("created_at")?.let(::parseIso),
            )
        }
    }

    fun triggerBuild(token: String, siteId: String) {
        request(token, "/sites/${URLEncoder.encode(siteId, "UTF-8")}/builds", post = true)
    }

    fun cancelDeploy(token: String, deployId: String) {
        request(token, "/deploys/${URLEncoder.encode(deployId, "UTF-8")}/cancel", post = true)
    }

    private fun get(token: String, path: String): String = request(token, path, post = false)

    private fun request(token: String, path: String, post: Boolean): String {
        val conn = URL(BASE + path).openConnection() as HttpURLConnection
        try {
            conn.connectTimeout = TIMEOUT_MS
            conn.readTimeout = TIMEOUT_MS
            conn.setRequestProperty("Authorization", "Bearer $token")
            conn.setRequestProperty("Accept", "application/json")
            conn.setRequestProperty("User-Agent", "NetlifyManager-Android-Widget")
            if (post) {
                conn.requestMethod = "POST"
                conn.doOutput = true
                conn.setFixedLengthStreamingMode(0)
            }
            val code = conn.responseCode
            if (code == 401 || code == 403) throw AuthException()
            if (code !in 200..299) throw IOException("HTTP $code")
            return conn.inputStream.bufferedReader().use { it.readText() }
        } finally {
            conn.disconnect()
        }
    }

    /** Parses Netlify's `2024-01-31T10:42:00.123Z` timestamps. */
    private fun parseIso(value: String): Long? = try {
        val fmt = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        fmt.parse(value.take(19))?.time
    } catch (e: Exception) {
        null
    }

    /** Human-readable form of a failed fetch, for the widget. */
    fun describe(e: Throwable): String = when (e) {
        is AuthException -> "Sign in again"
        is java.net.UnknownHostException, is java.net.ConnectException -> "Offline"
        is java.net.SocketTimeoutException -> "Timed out"
        is org.json.JSONException -> "Bad response"
        else -> e.message ?: "Failed"
    }
}
