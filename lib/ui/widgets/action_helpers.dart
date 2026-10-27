import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../core/widgets/pro_gate_popup.dart';
import '../../features/rewards/pro_feature.dart';

/// Shows a confirmation dialog. Returns true only when the user confirms.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  bool destructive = true,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            confirmLabel,
            style: TextStyle(
              color: destructive ? AppTheme.errorColor : AppTheme.primaryColor,
            ),
          ),
        ),
      ],
    ),
  );
  return confirmed == true;
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Runs a Pro-gated API mutation with a blocking progress dialog, then reports
/// the outcome in a snackbar. Returns true when [action] succeeded.
///
/// [feature] is what a rewarded ad unlocks when the user is not Pro.
Future<bool> runProAction(
  BuildContext context,
  WidgetRef ref, {
  required ProFeature feature,
  required Future<void> Function() action,
  required String successMessage,
  String errorPrefix = 'Failed',
}) async {
  final allowed = await showProGate(context, ref, feature: feature);
  if (!allowed || !context.mounted) return false;
  return runAction(
    context,
    action: action,
    successMessage: successMessage,
    errorPrefix: errorPrefix,
  );
}

Future<bool> runAction(
  BuildContext context, {
  required Future<void> Function() action,
  required String successMessage,
  String errorPrefix = 'Failed',
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor),
      ),
    ),
  );
  try {
    await action();
    navigator.pop();
    if (context.mounted) showSnack(context, successMessage);
    return true;
  } catch (e) {
    if (kDebugMode) debugPrint('[action] $errorPrefix: $e');
    navigator.pop();
    if (context.mounted) showSnack(context, '$errorPrefix: $e');
    return false;
  }
}

Future<void> copyToClipboard(
  BuildContext context,
  String text, {
  String label = 'Copied to clipboard',
}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showSnack(context, label);
}

/// Floating "add" button used by the list sections.
class AddFab extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const AddFab({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      heroTag: label,
      onPressed: onPressed,
      backgroundColor: AppTheme.primaryColor,
      foregroundColor: Colors.white,
      icon: const Icon(Icons.add),
      label: Text(label),
    );
  }
}

/// Small menu item row used in the per-item popup menus.
PopupMenuItem<T> menuItem<T>(
  T value,
  IconData icon,
  String label, {
  Color? color,
}) {
  return PopupMenuItem<T>(
    value: value,
    child: Row(
      children: [
        Icon(icon, size: 18, color: color ?? Colors.white70),
        const SizedBox(width: 12),
        Text(label, style: TextStyle(color: color)),
      ],
    ),
  );
}
