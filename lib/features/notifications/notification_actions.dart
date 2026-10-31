import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ui/widgets/action_helpers.dart';
import '../auth/auth_provider.dart';
import '../deploys/deploys_provider.dart';
import '../rewards/pro_feature.dart';
import 'notification_models.dart';
import 'notifications_provider.dart';

/// Action ids; `retry`, `cancel` and `view` are also sent by the native
/// notification buttons (`AppNotifier` in Kotlin).
abstract final class NotificationActionId {
  static const retry = 'retry';
  static const cancel = 'cancel';
  static const view = 'view';
  static const openSite = 'open_site';
  static const email = 'email';
  static const signIn = 'sign_in';
}

class NotificationAction {
  const NotificationAction(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;
}

const _viewDeploys = NotificationAction(
  NotificationActionId.view,
  'View deploys',
  Icons.rocket_launch_outlined,
);
const _retry = NotificationAction(
  NotificationActionId.retry,
  'Retry',
  Icons.refresh_rounded,
);

/// What can be done directly from a notification.
List<NotificationAction> actionsFor(AppNotification item) {
  if (item.type == 'digest') {
    return const [
      NotificationAction(
        NotificationActionId.email,
        'Email it',
        Icons.email_outlined,
      ),
    ];
  }
  if (item.type == 'account') {
    return const [
      NotificationAction(
        NotificationActionId.signIn,
        'Sign in',
        Icons.login_rounded,
      ),
    ];
  }
  return switch (item.kind) {
    NotificationType.deployFailed ||
    NotificationType.deployCancelled => const [_retry, _viewDeploys],
    NotificationType.buildStarted => [
      if (item.deployId != null)
        const NotificationAction(
          NotificationActionId.cancel,
          'Cancel build',
          Icons.stop_circle_outlined,
        ),
      _viewDeploys,
    ],
    NotificationType.deployPublished => [
      if (item.url != null)
        const NotificationAction(
          NotificationActionId.openSite,
          'Open site',
          Icons.open_in_new_rounded,
        ),
      _viewDeploys,
    ],
    NotificationType.formSubmission => const [
      NotificationAction(
        NotificationActionId.view,
        'View submissions',
        Icons.dynamic_form_outlined,
      ),
    ],
    NotificationType.deployLocked => const [_viewDeploys],
    null => const [],
  };
}

/// Where a notification's content lives in the app, if anywhere.
String? notificationLocation(AppNotification item) {
  final siteId = item.siteId;
  if (siteId == null || item.kind == null) return null;
  final target = item.kind == NotificationType.formSubmission
      ? 'section=forms'
      : 'tab=deploys';
  return '/sites/${Uri.encodeComponent(siteId)}'
      '?name=${Uri.encodeQueryComponent(item.siteName ?? siteId)}&$target';
}

/// Runs [actionId] for [item], with the same Pro gate as the rest of the app.
Future<void> performNotificationAction(
  BuildContext context,
  WidgetRef ref,
  AppNotification item,
  String actionId,
) async {
  ref.read(notificationInboxProvider.notifier).markRead(item.id);
  final siteId = item.siteId;
  switch (actionId) {
    case NotificationActionId.view:
      final location = notificationLocation(item);
      if (location != null) await context.push<void>(location);
    case NotificationActionId.openSite:
      final url = item.url;
      if (url == null) return;
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    case NotificationActionId.email:
      await launchUrl(_digestEmail(ref, item));
    case NotificationActionId.signIn:
      await ref.read(authProvider.notifier).logout();
    case NotificationActionId.retry:
      if (siteId == null) return;
      final ok = await runProAction(
        context,
        ref,
        feature: ProFeature.deploys,
        action: () => ref.read(deploysServiceProvider).triggerBuild(siteId),
        successMessage: 'Build started',
      );
      if (ok) ref.invalidate(deploysProvider(siteId));
    case NotificationActionId.cancel:
      final deployId = item.deployId;
      if (deployId == null) return;
      if (!await confirmAction(
        context,
        title: 'Cancel build',
        message: 'Stop the running build on ${item.siteName ?? 'this site'}?',
        confirmLabel: 'Cancel build',
      )) {
        return;
      }
      if (!context.mounted) return;
      final ok = await runProAction(
        context,
        ref,
        feature: ProFeature.deploys,
        action: () => ref.read(deploysServiceProvider).cancelDeploy(deployId),
        successMessage: 'Build cancelled',
      );
      if (ok && siteId != null) ref.invalidate(deploysProvider(siteId));
  }
}

Uri _digestEmail(WidgetRef ref, AppNotification item) {
  final address = ref.read(notificationPrefsProvider).emailAddress ?? '';
  return Uri(
    scheme: 'mailto',
    path: address,
    query: _encodeQuery({
      'subject': 'Netlify Manager: ${item.title}',
      'body': item.body,
    }),
  );
}

// Uri's queryParameters encodes spaces as "+", which mail apps show literally.
String _encodeQuery(Map<String, String> params) => params.entries
    .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
    .join('&');
