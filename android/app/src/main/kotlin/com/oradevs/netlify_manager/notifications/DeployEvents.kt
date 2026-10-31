package com.oradevs.netlify_manager.notifications

import com.oradevs.netlify_manager.widget.DeployInfo

/** Notification type names, shared with the `NotificationType` enum in Dart. */
object NotificationTypes {
    const val DEPLOY_FAILED = "deployFailed"
    const val DEPLOY_PUBLISHED = "deployPublished"
    const val DEPLOY_CANCELLED = "deployCancelled"
    const val BUILD_STARTED = "buildStarted"
    const val FORM_SUBMISSION = "formSubmission"
    const val DEPLOY_LOCKED = "deployLocked"
    const val DIGEST = "digest"
    const val ACCOUNT = "account"
    const val TEST = "test"
}

/** What the last check knew about a deploy. */
data class SeenDeploy(val kind: DeployInfo.Kind, val locked: Boolean)

data class DeployEvent(val type: String, val deploy: DeployInfo)

/** Turns two polls of a site's recent deploys into notification events. */
object DeployEvents {
    /**
     * [previous] is null on a site's first check: everything there is already
     * history, so it becomes the baseline and nothing is reported.
     * [newestSeenMs] stops a deploy that re-enters the polled window (because
     * a newer one was deleted) from being reported as new.
     * Events come back oldest first.
     */
    fun diff(
        previous: Map<String, SeenDeploy>?,
        newestSeenMs: Long?,
        current: List<DeployInfo>,
    ): List<DeployEvent> {
        if (previous == null) return emptyList()
        val events = ArrayList<DeployEvent>()
        for (deploy in current.asReversed()) {
            val id = deploy.id ?: continue
            val seen = previous[id]
            if (seen == null) {
                val created = deploy.createdAtMs
                if (newestSeenMs != null && created != null && created < newestSeenMs) continue
                typeFor(deploy.kind)?.let { events += DeployEvent(it, deploy) }
                continue
            }
            if (seen.kind != deploy.kind) {
                typeFor(deploy.kind)?.let { events += DeployEvent(it, deploy) }
            }
            if (seen.locked != deploy.locked) {
                events += DeployEvent(NotificationTypes.DEPLOY_LOCKED, deploy)
            }
        }
        return events
    }

    private fun typeFor(kind: DeployInfo.Kind): String? = when (kind) {
        DeployInfo.Kind.READY -> NotificationTypes.DEPLOY_PUBLISHED
        DeployInfo.Kind.BUILDING -> NotificationTypes.BUILD_STARTED
        DeployInfo.Kind.FAILED -> NotificationTypes.DEPLOY_FAILED
        DeployInfo.Kind.CANCELLED -> NotificationTypes.DEPLOY_CANCELLED
        DeployInfo.Kind.OTHER -> null
    }

    /** Whether [hour] (0-23) falls in quiet hours; the range may wrap midnight. */
    fun isQuietHour(hour: Int, start: Int?, end: Int?): Boolean {
        if (start == null || end == null || start == end) return false
        return if (start < end) hour in start until end else hour >= start || hour < end
    }
}
