import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../data/firestore/firestore_collections.dart';
import '../../domain/models/app_notification.dart';
import 'notification_service.dart';

/// Current OS notification authorization status (no prompt). Invalidated on app
/// resume so the "notifications disabled" banner reflects a Settings toggle the
/// moment the user comes back. `denied`/`notDetermined` → banner is shown.
final notificationPermissionProvider = FutureProvider<AuthorizationStatus>((
  ref,
) {
  final authState = ref.watch(authNotifierProvider).valueOrNull;
  if (authState is! AuthAuthenticated) {
    return Future.value(AuthorizationStatus.authorized);
  }
  return NotificationService.currentStatus();
});

/// Stream of the current user's notifications, newest first, capped at 50.
final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final authState = ref.watch(authNotifierProvider).valueOrNull;
  if (authState is! AuthAuthenticated) return Stream.value(const []);
  final db = ref.watch(firestoreProvider);
  return FirestoreCollections.notifications(db: db, uid: authState.user.id)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((qs) => qs.docs.map((d) => d.data()).toList());
});

/// Derived count of unread notifications: drives the bell badge.
final unreadNotificationsCountProvider = Provider<int>((ref) {
  final list = ref.watch(notificationsProvider).valueOrNull ?? [];
  return list.where((n) => !n.read).length;
});

/// Marks a single notification as read.
Future<void> markNotificationRead({
  required FirebaseFirestore db,
  required String uid,
  required String notifId,
}) async {
  await FirestoreCollections.notifications(
    db: db,
    uid: uid,
  ).doc(notifId).update({'read': true});
}

/// Batch-marks all unread notifications as read.
Future<void> markAllNotificationsRead({
  required FirebaseFirestore db,
  required String uid,
  required List<AppNotification> notifications,
}) async {
  final unread = notifications.where((n) => !n.read).toList();
  if (unread.isEmpty) return;
  final batch = db.batch();
  final col = FirestoreCollections.notifications(db: db, uid: uid);
  for (final n in unread) {
    batch.update(col.doc(n.id), {'read': true});
  }
  await batch.commit();
}

/// Deletes notifications for good: the owner may, the rules allow it.
Future<void> deleteNotifications({
  required FirebaseFirestore db,
  required String uid,
  required Iterable<String> ids,
}) async {
  final col = FirestoreCollections.notifications(db: db, uid: uid);
  final list = ids.toList();
  for (var i = 0; i < list.length; i += 400) {
    final batch = db.batch();
    for (final id in list.skip(i).take(400)) {
      batch.delete(col.doc(id));
    }
    await batch.commit();
  }
}

/// Best-effort existence probe for a notification's deep-link target, used to
/// keep a tap from landing on a dead chat/booking screen.
///
/// Treated as "gone" both when the document genuinely doesn't exist AND when
/// the read itself is denied: the chats/bookings security rules dereference
/// `resource.data` to check participation, so a deleted parent document makes
/// Firestore throw permission-denied rather than return an absent snapshot
/// (verified against the emulator, not assumed). Either outcome means the
/// same thing for the caller: do not navigate there.
Future<bool> notificationTargetExists({
  required FirebaseFirestore db,
  String? chatId,
  String? bookingId,
}) async {
  try {
    if (chatId != null) {
      return (await db.collection('chats').doc(chatId).get()).exists;
    }
    if (bookingId != null) {
      return (await db.collection('bookings').doc(bookingId).get()).exists;
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Reads the permission without prompting; a seam for widget tests.
final notificationStatusReaderProvider =
    Provider<Future<AuthorizationStatus> Function()>(
      (_) => NotificationService.currentStatus,
    );
