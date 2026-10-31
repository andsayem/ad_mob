package com.oradevs.netlify_manager.notifications

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.oradevs.netlify_manager.MainActivity
import com.oradevs.netlify_manager.R
import com.oradevs.netlify_manager.widget.NetlifyApi
import com.oradevs.netlify_manager.widget.WidgetStore
import java.util.concurrent.Executors

/** Posts system notifications. One Android channel per kind of alert, so users can tune each one in system settings. */
object AppNotifier {
    const val ACTION_OPEN = "com.oradevs.netlify_manager.OPEN_NOTIFICATION"
    const val EXTRA_ITEM_ID = "notification_id"
    const val EXTRA_ACTION = "notification_action"

    const val ACTION_RETRY = "retry"
    const val ACTION_CANCEL = "cancel"
    const val ACTION_VIEW = "view"

    private const val CHANNEL_FAILURES = "deploy_failures"
    private const val CHANNEL_UPDATES = "deploy_updates"
    private const val CHANNEL_ACTIVITY = "build_activity"
    private const val CHANNEL_FORMS = "form_submissions"
    private const val CHANNEL_DIGEST = "digests"
    private const val CHANNEL_ACCOUNT = "account"

    private const val SUMMARY_ID = 9001
    private const val ACCENT = 0xFF00AD9F.toInt()

    fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = ctx.getSystemService(NotificationManager::class.java) ?: return
        fun channel(id: String, name: String, description: String, importance: Int) =
            NotificationChannel(id, name, importance).apply { this.description = description }
        manager.createNotificationChannels(
            listOf(
                channel(CHANNEL_FAILURES, "Deploy failures", "A build or deploy failed", NotificationManager.IMPORTANCE_HIGH),
                channel(CHANNEL_UPDATES, "Deploy updates", "Deploys published, cancelled or locked", NotificationManager.IMPORTANCE_DEFAULT),
                channel(CHANNEL_ACTIVITY, "Build activity", "A new build started", NotificationManager.IMPORTANCE_LOW),
                channel(CHANNEL_FORMS, "Form submissions", "Someone submitted a form on your site", NotificationManager.IMPORTANCE_DEFAULT),
                channel(CHANNEL_DIGEST, "Digests", "Daily or weekly summaries", NotificationManager.IMPORTANCE_LOW),
                channel(CHANNEL_ACCOUNT, "Account", "Problems with your Netlify sign-in", NotificationManager.IMPORTANCE_HIGH),
            ),
        )
    }

    private fun channelFor(type: String) = when (type) {
        NotificationTypes.DEPLOY_FAILED -> CHANNEL_FAILURES
        NotificationTypes.BUILD_STARTED -> CHANNEL_ACTIVITY
        NotificationTypes.FORM_SUBMISSION -> CHANNEL_FORMS
        NotificationTypes.DIGEST -> CHANNEL_DIGEST
        NotificationTypes.ACCOUNT -> CHANNEL_ACCOUNT
        else -> CHANNEL_UPDATES
    }

    fun post(ctx: Context, item: NotificationItem, isPro: Boolean, email: String? = null) {
        val builder = baseBuilder(ctx, channelFor(item.type), item.title, item.body)
            .setContentIntent(openIntent(ctx, item, null))
        addActions(ctx, builder, item, isPro, email)
        notify(ctx, item.systemId, builder)
    }

    /** One alert standing in for several, opening the in-app list. */
    fun postSummary(ctx: Context, count: Int) {
        val intent = Intent(ctx, MainActivity::class.java)
            .setAction(ACTION_OPEN)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val pending = PendingIntent.getActivity(
            ctx,
            SUMMARY_ID,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = baseBuilder(ctx, CHANNEL_UPDATES, "$count updates on your sites", "Tap to see what happened")
            .setContentIntent(pending)
        notify(ctx, SUMMARY_ID, builder)
    }

    /** Replaces the notification an action button was pressed on with its outcome. */
    fun postActionResult(ctx: Context, systemId: Int, title: String, body: String, itemId: String?) {
        val intent = Intent(ctx, MainActivity::class.java)
            .setAction(ACTION_OPEN)
            .putExtra(EXTRA_ITEM_ID, itemId)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val pending = PendingIntent.getActivity(
            ctx,
            systemId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = baseBuilder(ctx, CHANNEL_ACTIVITY, title, body).setContentIntent(pending)
        notify(ctx, systemId, builder)
    }

    fun cancel(ctx: Context, item: NotificationItem) {
        NotificationManagerCompat.from(ctx).cancel(item.systemId)
    }

    fun cancelAll(ctx: Context) {
        NotificationManagerCompat.from(ctx).cancelAll()
    }

    private fun baseBuilder(ctx: Context, channel: String, title: String, body: String) =
        NotificationCompat.Builder(ctx, channel)
            .setSmallIcon(R.drawable.ic_stat_netlify)
            .setColor(ACCENT)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)

    private fun notify(ctx: Context, id: Int, builder: NotificationCompat.Builder) {
        ensureChannels(ctx)
        val granted = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(ctx, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        if (!granted) return
        NotificationManagerCompat.from(ctx).notify(id, builder.build())
    }

    private fun addActions(
        ctx: Context,
        builder: NotificationCompat.Builder,
        item: NotificationItem,
        isPro: Boolean,
        email: String?,
    ) {
        fun add(label: String, pending: PendingIntent) = builder.addAction(0, label, pending)

        // Deploy controls run right here for Pro. Free users land in the app,
        // where the usual Pro gate offers the rewarded-ad unlock.
        fun deployAction(label: String, action: String) = add(
            label,
            if (isPro) backgroundIntent(ctx, item, action) else openIntent(ctx, item, action),
        )

        when (item.type) {
            NotificationTypes.DEPLOY_FAILED -> {
                deployAction("Retry", ACTION_RETRY)
                add("View deploys", openIntent(ctx, item, ACTION_VIEW))
            }
            NotificationTypes.DEPLOY_CANCELLED -> {
                deployAction("Retry", ACTION_RETRY)
                add("View deploys", openIntent(ctx, item, ACTION_VIEW))
            }
            NotificationTypes.BUILD_STARTED -> {
                if (item.deployId != null) deployAction("Cancel build", ACTION_CANCEL)
                add("View deploys", openIntent(ctx, item, ACTION_VIEW))
            }
            NotificationTypes.DEPLOY_PUBLISHED -> {
                item.url?.let { add("Open site", viewIntent(ctx, item, Uri.parse(it))) }
                add("View deploys", openIntent(ctx, item, ACTION_VIEW))
            }
            NotificationTypes.FORM_SUBMISSION -> add("View submissions", openIntent(ctx, item, ACTION_VIEW))
            NotificationTypes.DEPLOY_LOCKED -> add("View deploys", openIntent(ctx, item, ACTION_VIEW))
            NotificationTypes.DIGEST -> add("Email it", emailIntent(ctx, item, email))
        }
    }

    private fun requestCode(item: NotificationItem, slot: String) = (item.id + slot).hashCode()

    private fun openIntent(ctx: Context, item: NotificationItem, action: String?): PendingIntent {
        val intent = Intent(ctx, MainActivity::class.java)
            .setAction(ACTION_OPEN)
            .putExtra(EXTRA_ITEM_ID, item.id)
            .putExtra(EXTRA_ACTION, action)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            ctx,
            requestCode(item, "open$action"),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun viewIntent(ctx: Context, item: NotificationItem, uri: Uri): PendingIntent = PendingIntent.getActivity(
        ctx,
        requestCode(item, "view"),
        Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun emailIntent(ctx: Context, item: NotificationItem, email: String?): PendingIntent {
        val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
            .putExtra(Intent.EXTRA_SUBJECT, "Netlify Manager: ${item.title}")
            .putExtra(Intent.EXTRA_TEXT, item.body)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (email != null) intent.putExtra(Intent.EXTRA_EMAIL, arrayOf(email))
        return PendingIntent.getActivity(
            ctx,
            requestCode(item, "email"),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun backgroundIntent(ctx: Context, item: NotificationItem, action: String): PendingIntent {
        val intent = Intent(ctx, NotificationActionReceiver::class.java)
            .setAction(action)
            .putExtra(EXTRA_ITEM_ID, item.id)
        return PendingIntent.getBroadcast(
            ctx,
            requestCode(item, action),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

/** Runs a notification's deploy action without opening the app (Pro). */
class NotificationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        val action = intent.action ?: return
        val item = intent.getStringExtra(AppNotifier.EXTRA_ITEM_ID)?.let { NotificationStore.find(app, it) } ?: return
        val pending = goAsync()
        executor.execute {
            try {
                perform(app, action, item)
                NotificationStore.markRead(app, item.id)
            } finally {
                pending.finish()
            }
        }
    }

    private fun perform(ctx: Context, action: String, item: NotificationItem) {
        val site = item.siteName ?: "your site"
        val verb = if (action == AppNotifier.ACTION_CANCEL) "cancel the build" else "retry the deploy"
        val failure: String? = try {
            val token = WidgetStore.readToken(ctx) ?: throw NetlifyApi.AuthException()
            val deployId = item.deployId
            when {
                action == AppNotifier.ACTION_CANCEL && deployId != null -> NetlifyApi.cancelDeploy(token, deployId)
                action == AppNotifier.ACTION_RETRY && item.siteId != null -> NetlifyApi.triggerBuild(token, item.siteId)
                else -> throw IllegalStateException("Nothing to act on")
            }
            null
        } catch (e: Exception) {
            Log.w("NetlifyNotify", "$action failed", e)
            NetlifyApi.describe(e)
        }
        if (failure != null) {
            AppNotifier.postActionResult(ctx, item.systemId, "Couldn't $verb", "$site · $failure", item.id)
        } else if (action == AppNotifier.ACTION_CANCEL) {
            AppNotifier.postActionResult(ctx, item.systemId, "Build cancelled · $site", "The build was stopped", item.id)
        } else {
            AppNotifier.postActionResult(ctx, item.systemId, "Build started · $site", "Retrying the deploy", item.id)
        }
    }

    private companion object {
        val executor = Executors.newSingleThreadExecutor()
    }
}
