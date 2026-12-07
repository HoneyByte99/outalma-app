import 'dart:async';

import 'package:go_router/go_router.dart';

import '../domain/enums/active_mode.dart';
import '../domain/models/app_notification.dart';
import 'notification_route.dart';
import 'router.dart';

/// A stored notification as a push payload, so both taps take one path.
Map<String, dynamic> notificationData(AppNotification n) => {
  'type': n.type,
  if (n.chatId != null) 'chatId': n.chatId,
  if (n.bookingId != null) 'bookingId': n.bookingId,
  if (n.audience != null) 'audience': n.audience,
};

/// Opens a notification's target in its mode, through [router]: a mode switch removes the tapped page.
Future<void> openNotificationTarget({
  required GoRouter router,
  required Map<String, dynamic> data,
  required ActiveMode currentMode,
  required Future<void> Function(ActiveMode mode) switchMode,
  required Future<bool> Function() targetExists,
  required void Function() onGone,
  Duration settle = const Duration(milliseconds: 350),
}) async {
  final route = notificationRouteForData(data);
  if (route == null) return;

  // Probe first, so a stale tap neither opens a dead screen nor switches mode.
  if (!await targetExists()) {
    onGone();
    return;
  }

  final mode = activeModeForAudience(
    notificationAudienceFor(
      audience: data['audience'] as String?,
      type: data['type'] as String?,
    ),
  );
  if (mode != null && mode != currentMode) {
    await switchMode(mode);
    // Let the redirect land on the new mode's home before stacking on it.
    await Future<void>.delayed(settle);
  }

  // The dashboard is a tab of the shell: go to it rather than stack it.
  if (route == AppRoutes.providerHome) {
    router.go(route);
  } else {
    unawaited(router.push(route));
  }
}
