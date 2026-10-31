package com.oradevs.netlify_manager.notifications

import android.content.Context
import android.util.Log
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import com.oradevs.netlify_manager.widget.DeployInfo
import com.oradevs.netlify_manager.widget.NetlifyApi
import com.oradevs.netlify_manager.widget.SiteRef
import com.oradevs.netlify_manager.widget.WidgetStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.Calendar
import java.util.UUID
import java.util.concurrent.TimeUnit

/** Polls Netlify for changes on the watched sites and reports them. */
object NotificationChecker {
    private const val TAG = "NetlifyNotify"
    private const val WORK_NAME = "deploy_check"

    /** Deploys compared per check; more than this between checks is rare. */
    private const val DEPLOYS_PER_CHECK = 5

    /** Above this many alerts from a single check, send one summary instead. */
    private const val MAX_ALERTS_PER_CHECK = 3

    private const val DIGEST_HOUR = 9
    private const val DAY_MS = 24L * 60 * 60 * 1000

    /**
     * Starts, updates or stops the periodic check to match the stored
     * configuration. WorkManager survives reboots and respects Doze, and the
     * network constraint avoids waking up just to fail while offline.
     */
    fun schedule(ctx: Context) {
        val config = NotificationStore.readConfig(ctx)
        val manager = WorkManager.getInstance(ctx)
        if (config == null || !config.isActive || WidgetStore.readToken(ctx) == null) {
            manager.cancelUniqueWork(WORK_NAME)
            return
        }
        val request = PeriodicWorkRequestBuilder<DeployCheckWorker>(config.intervalMinutes, TimeUnit.MINUTES)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .build()
        manager.enqueueUniquePeriodicWork(WORK_NAME, ExistingPeriodicWorkPolicy.UPDATE, request)
    }

    fun stop(ctx: Context) {
        WorkManager.getInstance(ctx).cancelUniqueWork(WORK_NAME)
    }

    /**
     * Runs one check and returns the new items. With [appVisible] the items
     * only go to the in-app list: a system alert for what the user is already
     * looking at is noise.
     */
    @Synchronized
    fun run(ctx: Context, appVisible: Boolean): List<NotificationItem> {
        val config = NotificationStore.readConfig(ctx) ?: return emptyList()
        val token = WidgetStore.readToken(ctx) ?: return emptyList()
        if (!config.isActive) return emptyList()

        val fresh = ArrayList<NotificationItem>()
        try {
            for (site in config.sites) {
                try {
                    fresh += checkSite(ctx, token, site, config)
                } catch (e: NetlifyApi.AuthException) {
                    throw e
                } catch (e: Exception) {
                    // Offline or a bad response: state is untouched, so the next
                    // check picks up whatever this one missed.
                    Log.w(TAG, "check failed for ${site.name}: ${NetlifyApi.describe(e)}")
                }
            }
            NotificationStore.setAuthAlerted(ctx, false)
        } catch (e: NetlifyApi.AuthException) {
            if (!NotificationStore.authAlerted(ctx)) {
                NotificationStore.setAuthAlerted(ctx, true)
                fresh += item(
                    NotificationTypes.ACCOUNT,
                    "Sign in again",
                    "Netlify rejected your token, so your sites aren't being monitored.",
                    site = null,
                    deployId = null,
                    url = null,
                    config = config,
                )
            }
        }

        NotificationStore.addItems(ctx, fresh)
        if (!appVisible) alert(ctx, config, fresh)
        postDigestIfDue(ctx, config)
        return fresh.filter { it.inApp }
    }

    private fun checkSite(
        ctx: Context,
        token: String,
        site: SiteRef,
        config: NotificationConfig,
    ): List<NotificationItem> {
        val state = NotificationStore.readSiteState(ctx, site.id)
        val deploys = NetlifyApi.recentDeploys(token, site.id, DEPLOYS_PER_CHECK)
        val events = DeployEvents.diff(state?.deploys, state?.newestDeployMs, deploys)
            .filter { it.type in config.monitoredTypes }
        val items = events.mapTo(ArrayList()) { deployItem(site, it, config) }

        var newestSubmission = state?.newestSubmissionMs
        if (NotificationTypes.FORM_SUBMISSION in config.monitoredTypes) {
            val submissions = NetlifyApi.recentSubmissions(token, site.id)
            val latest = submissions.mapNotNull { it.createdAtMs }.maxOrNull()
            // The first look, like the first deploy check, is only a baseline.
            if (state != null && newestSubmission != null) {
                val since = newestSubmission
                val added = submissions.filter { (it.createdAtMs ?: 0) > since }
                if (added.isNotEmpty()) items += submissionItem(site, added, config)
            }
            newestSubmission = maxOf(latest ?: 0, newestSubmission ?: 0)
        }

        NotificationStore.saveSiteState(
            ctx,
            site.id,
            SiteState(
                deploys = deploys.filter { it.id != null }
                    .associate { it.id!! to SeenDeploy(it.kind, it.locked) },
                newestDeployMs = listOfNotNull(
                    state?.newestDeployMs,
                    deploys.mapNotNull { it.createdAtMs }.maxOrNull(),
                ).maxOrNull(),
                newestSubmissionMs = newestSubmission,
            ),
        )
        return items
    }

    private fun alert(ctx: Context, config: NotificationConfig, fresh: List<NotificationItem>) {
        val alerts = fresh.filter { it.type == NotificationTypes.ACCOUNT || it.type in config.push }
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        if (DeployEvents.isQuietHour(hour, config.quietStart, config.quietEnd)) {
            NotificationStore.setQuietHeld(ctx, NotificationStore.quietHeld(ctx) + alerts.size)
            return
        }
        val held = NotificationStore.quietHeld(ctx)
        if (held > 0) NotificationStore.setQuietHeld(ctx, 0)
        when {
            alerts.size + held > MAX_ALERTS_PER_CHECK || held > 0 ->
                AppNotifier.postSummary(ctx, alerts.size + held)
            else -> alerts.forEach { AppNotifier.post(ctx, it, config.isPro) }
        }
    }

    // ── Digest ──────────────────────────────────────────────────────────

    private fun postDigestIfDue(ctx: Context, config: NotificationConfig) {
        val period = when (config.digest) {
            "daily" -> DAY_MS
            "weekly" -> 7 * DAY_MS
            else -> return
        }
        val now = System.currentTimeMillis()
        val last = NotificationStore.lastDigestMs(ctx)
        if (last == 0L) {
            // Just switched on: start counting from now, nothing to send yet.
            NotificationStore.setLastDigestMs(ctx, now)
            return
        }
        // Slack of an hour keeps the send time from creeping later each period,
        // since periodic checks never land exactly on the hour.
        if (now - last < period - 60 * 60 * 1000) return
        if (Calendar.getInstance().get(Calendar.HOUR_OF_DAY) < DIGEST_HOUR) return
        NotificationStore.setLastDigestMs(ctx, now)
        val digest = buildDigest(ctx, config, since = last) ?: return
        NotificationStore.addItems(ctx, listOf(digest))
        AppNotifier.post(ctx, digest, config.isPro, email = config.email)
    }

    /** Null when nothing happened in the period: an empty digest is just noise. */
    fun buildDigest(ctx: Context, config: NotificationConfig, since: Long): NotificationItem? {
        val covered = NotificationStore.readItems(ctx).filter {
            it.createdAtMs >= since && it.type in config.digestTypes
        }
        if (covered.isEmpty()) return null
        val failed = covered.count { it.type == NotificationTypes.DEPLOY_FAILED }
        val sites = covered.mapNotNull { it.siteName }.distinct().size
        val name = if (config.digest == "weekly") "Weekly" else "Daily"
        val lines = covered.groupBy { it.siteName ?: "Other" }.entries.joinToString("\n\n") { (site, items) ->
            "$site\n" + items.joinToString("\n") { "• ${it.title}: ${it.body}" }
        }
        val headline = buildString {
            append("${covered.size} update${if (covered.size == 1) "" else "s"}")
            if (failed > 0) append(", $failed failed")
            append(" across $sites site${if (sites == 1) "" else "s"}")
        }
        return item(
            NotificationTypes.DIGEST,
            "$name digest · $headline",
            lines,
            site = null,
            deployId = null,
            url = null,
            config = config,
            alwaysInApp = true,
        )
    }

    // ── Item content ────────────────────────────────────────────────────

    private fun item(
        type: String,
        title: String,
        body: String,
        site: SiteRef?,
        deployId: String?,
        url: String?,
        config: NotificationConfig,
        alwaysInApp: Boolean = type == NotificationTypes.ACCOUNT,
    ) = NotificationItem(
        id = UUID.randomUUID().toString(),
        type = type,
        title = title,
        body = body,
        siteId = site?.id,
        siteName = site?.name,
        deployId = deployId,
        url = url,
        createdAtMs = System.currentTimeMillis(),
        read = false,
        inApp = alwaysInApp || type in config.inApp || type in config.push,
    )

    fun deployItem(site: SiteRef, event: DeployEvent, config: NotificationConfig): NotificationItem {
        val deploy = event.deploy
        val where = deploy.branch ?: deploy.context
        val summary = listOfNotNull(deploy.title?.lineSequence()?.firstOrNull(), where).joinToString(" · ")
        val (title, body) = when (event.type) {
            NotificationTypes.DEPLOY_FAILED ->
                "Deploy failed · ${site.name}" to (deploy.errorMessage ?: summary.ifEmpty { "The build did not finish" })
            NotificationTypes.DEPLOY_PUBLISHED ->
                "Published · ${site.name}" to summary.ifEmpty { "Your new deploy is live" }
            NotificationTypes.DEPLOY_CANCELLED ->
                "Deploy cancelled · ${site.name}" to summary.ifEmpty { "The deploy did not go live" }
            NotificationTypes.BUILD_STARTED ->
                "Build started · ${site.name}" to summary.ifEmpty { "A new build is running" }
            else ->
                (if (deploy.locked) "Deploys locked · ${site.name}" else "Deploys unlocked · ${site.name}") to
                    (if (deploy.locked) "New deploys won't publish automatically" else "New deploys will publish automatically")
        }
        val url = site.url ?: deploy.url
        return item(event.type, title, body, site, deploy.id, url, config)
    }

    private fun submissionItem(
        site: SiteRef,
        added: List<NetlifyApi.SubmissionInfo>,
        config: NotificationConfig,
    ): NotificationItem {
        val first = added.first()
        val form = first.formName ?: "a form"
        val body = if (added.size == 1) {
            listOfNotNull(first.name ?: first.email, "on $form").joinToString(" ")
        } else {
            "${added.size} new submissions"
        }
        return item(NotificationTypes.FORM_SUBMISSION, "New form submission · ${site.name}", body, site, null, null, config)
    }

    /** A sample for "send a test notification", using the first watched site. */
    fun sampleItem(config: NotificationConfig?, type: String): NotificationItem {
        val site = config?.sites?.firstOrNull() ?: SiteRef("sample", "your-site", null)
        val sample = NotificationConfig(
            isPro = config?.isPro ?: false,
            inApp = setOf(type),
            push = setOf(type),
            digestTypes = emptySet(),
            sites = listOf(site),
            intervalMinutes = 60,
            quietStart = null,
            quietEnd = null,
            digest = "off",
            email = null,
        )
        return when (type) {
            NotificationTypes.FORM_SUBMISSION ->
                item(type, "New form submission · ${site.name}", "Ada Lovelace on contact (sample)", site, null, null, sample)
            NotificationTypes.TEST ->
                item(type, "Notifications are working", "Deploy alerts for your sites will look like this.", null, null, null, sample)
            NotificationTypes.DIGEST ->
                item(type, "Daily digest · 2 updates, 1 failed across 1 site", "${site.name}\n• Published: Update homepage\n• Deploy failed: Build script returned non-zero exit code", null, null, null, sample)
            else -> {
                val kind = when (type) {
                    NotificationTypes.DEPLOY_FAILED -> "error"
                    NotificationTypes.DEPLOY_PUBLISHED -> "ready"
                    NotificationTypes.BUILD_STARTED -> "building"
                    else -> "rejected"
                }
                deployItem(
                    site,
                    DeployEvent(
                        type,
                        DeployInfo(
                            state = kind,
                            title = "Sample: update homepage",
                            branch = "main",
                            context = "production",
                            createdAtMs = null,
                            deployTimeSec = null,
                            errorMessage = if (kind == "error") "Sample: build script returned non-zero exit code" else null,
                            id = null,
                            locked = type == NotificationTypes.DEPLOY_LOCKED,
                        ),
                    ),
                    sample,
                )
            }
        }
    }
}

class DeployCheckWorker(ctx: Context, params: WorkerParameters) : CoroutineWorker(ctx, params) {
    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        NotificationChecker.run(applicationContext, appVisible = AppVisibility.isVisible)
        Result.success()
    }
}

/** Whether MainActivity is on screen; ad activities count as away. */
object AppVisibility {
    @Volatile
    var isVisible = false
}
