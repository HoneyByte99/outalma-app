import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/notification/notification_providers.dart';
import 'confirm_sheet.dart';

/// Asked once per session at most, so "Plus tard" is respected.
final _askedThisSessionProvider = StateProvider<bool>((_) => false);

/// Explains why notifications matter at a moment that shows it, then lets the
/// system prompt appear. Nothing happens once the user has already answered
/// the system, or when they said later in this session.
Future<void> askForNotificationsInContext(
  BuildContext context,
  WidgetRef ref, {
  required String message,
}) async {
  if (ref.read(_askedThisSessionProvider)) return;
  AuthorizationStatus status;
  try {
    status = await ref.read(notificationStatusReaderProvider)();
  } catch (_) {
    return;
  }
  if (status != AuthorizationStatus.notDetermined || !context.mounted) return;
  ref.read(_askedThisSessionProvider.notifier).state = true;
  final l10n = AppLocalizations.of(context)!;
  final yes = await showConfirmSheet(
    context,
    title: l10n.notifPromptTitle,
    message: message,
    confirmLabel: l10n.notifPromptAllow,
    cancelLabel: l10n.notifPromptLater,
    confirmKey: const Key('notif-prompt-allow'),
  );
  if (yes) ref.read(notificationPromptAllowedProvider.notifier).state = true;
}
