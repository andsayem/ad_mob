package com.oradevs.netlify_manager.notifications

import com.oradevs.netlify_manager.widget.DeployInfo
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DeployEventsTest {
    private fun deploy(
        id: String,
        state: String,
        createdAt: Long = 100,
        locked: Boolean = false,
        error: String? = null,
    ) = DeployInfo(
        state = state,
        title = null,
        branch = "main",
        context = "production",
        createdAtMs = createdAt,
        deployTimeSec = null,
        errorMessage = error,
        id = id,
        locked = locked,
    )

    private fun types(events: List<DeployEvent>) = events.map { it.type }

    @Test
    fun firstCheckIsOnlyABaseline() {
        val current = listOf(deploy("a", "error"), deploy("b", "ready"))
        assertTrue(DeployEvents.diff(null, null, current).isEmpty())
    }

    @Test
    fun unchangedDeploysReportNothing() {
        val seen = mapOf("a" to SeenDeploy(DeployInfo.Kind.READY, false))
        assertTrue(DeployEvents.diff(seen, 100, listOf(deploy("a", "ready"))).isEmpty())
    }

    @Test
    fun newDeployIsReportedByItsCurrentState() {
        val seen = mapOf("a" to SeenDeploy(DeployInfo.Kind.READY, false))
        fun newDeploy(state: String, error: String? = null) =
            types(DeployEvents.diff(seen, 100, listOf(deploy("b", state, createdAt = 200, error = error))))

        assertEquals(listOf(NotificationTypes.BUILD_STARTED), newDeploy("building"))
        assertEquals(listOf(NotificationTypes.DEPLOY_PUBLISHED), newDeploy("ready"))
        assertEquals(listOf(NotificationTypes.DEPLOY_FAILED), newDeploy("error", "Build script failed"))
        assertEquals(listOf(NotificationTypes.DEPLOY_CANCELLED), newDeploy("error", "Canceled build"))
    }

    @Test
    fun stateChangesAreReported() {
        val seen = mapOf("a" to SeenDeploy(DeployInfo.Kind.BUILDING, false))
        assertEquals(
            listOf(NotificationTypes.DEPLOY_PUBLISHED),
            types(DeployEvents.diff(seen, 100, listOf(deploy("a", "ready")))),
        )
        assertEquals(
            listOf(NotificationTypes.DEPLOY_FAILED),
            types(DeployEvents.diff(seen, 100, listOf(deploy("a", "error", error = "Failed")))),
        )
    }

    @Test
    fun movingBetweenBuildingStatesIsNotReportedTwice() {
        val seen = mapOf("a" to SeenDeploy(DeployInfo.Kind.BUILDING, false))
        assertTrue(DeployEvents.diff(seen, 100, listOf(deploy("a", "uploading"))).isEmpty())
    }

    @Test
    fun lockChangesAreReported() {
        val seen = mapOf("a" to SeenDeploy(DeployInfo.Kind.READY, false))
        assertEquals(
            listOf(NotificationTypes.DEPLOY_LOCKED),
            types(DeployEvents.diff(seen, 100, listOf(deploy("a", "ready", locked = true)))),
        )
    }

    @Test
    fun oldDeployReenteringTheWindowIsIgnored() {
        val seen = mapOf("new" to SeenDeploy(DeployInfo.Kind.READY, false))
        val current = listOf(deploy("new", "ready", createdAt = 200), deploy("old", "error", createdAt = 50))
        assertTrue(DeployEvents.diff(seen, 200, current).isEmpty())
    }

    @Test
    fun eventsComeBackOldestFirst() {
        val seen = mapOf("a" to SeenDeploy(DeployInfo.Kind.READY, false))
        val current = listOf(
            deploy("c", "building", createdAt = 300),
            deploy("b", "error", createdAt = 200, error = "Failed"),
            deploy("a", "ready", createdAt = 100),
        )
        assertEquals(
            listOf(NotificationTypes.DEPLOY_FAILED, NotificationTypes.BUILD_STARTED),
            types(DeployEvents.diff(seen, 100, current)),
        )
    }

    @Test
    fun quietHoursHandleMidnightWrap() {
        assertTrue(DeployEvents.isQuietHour(23, 22, 7))
        assertTrue(DeployEvents.isQuietHour(3, 22, 7))
        assertFalse(DeployEvents.isQuietHour(7, 22, 7))
        assertFalse(DeployEvents.isQuietHour(12, 22, 7))
        assertTrue(DeployEvents.isQuietHour(10, 9, 17))
        assertFalse(DeployEvents.isQuietHour(17, 9, 17))
        assertFalse(DeployEvents.isQuietHour(10, null, null))
        assertFalse(DeployEvents.isQuietHour(10, 9, 9))
    }
}
