import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_theme.dart';
import '../../app/notification_open.dart';
import '../../app/notification_tap_guard.dart';
import '../../core/utils/date_utils.dart' as date_utils;
import '../../app/router.dart';
import '../../domain/enums/booking_status.dart';
import '../shared/capsule_segments.dart';
import '../shared/confirm_sheet.dart';
import '../shared/empty_state_view.dart';
import '../shared/booking_status_pill.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../application/notification/notification_providers.dart';
import '../../application/user/user_providers.dart';
import '../../domain/enums/active_mode.dart';
import '../../domain/models/app_notification.dart';
import '../../../l10n/app_localizations.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  // Selected tab; defaults to the active app mode so the user lands on the role
  // they're currently operating as.
  late ActiveMode _tab;

  @override
  void initState() {
    super.initState();
    _tab = ref.read(activeModeProvider);
  }

  /// Whether a notification belongs in [tab]. `both` (ambiguous legacy notifs)
  /// appear under both tabs so nothing is ever hidden.
  bool _inTab(AppNotification n, ActiveMode tab) {
    final a = notificationAudienceOf(n);
    if (a == NotificationAudience.both) return true;
    return tab == ActiveMode.client
        ? a == NotificationAudience.client
        : a == NotificationAudience.provider;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final notifAsync = ref.watch(notificationsProvider);
    final db = ref.read(firestoreProvider);
    final authState = ref.watch(authNotifierProvider).valueOrNull;
    final uid = authState is AuthAuthenticated ? authState.user.id : null;
    final tab = _tab;

    return Scaffold(
      backgroundColor: oc.background,
      appBar: AppBar(
        title: Text(l10n.notificationsTitle),
        surfaceTintColor: Colors.transparent,
        actions: [
          notifAsync.maybeWhen(
            data: (list) {
              // One action on the visible tab: read what is new, then clear what is read.
              final visible = list.where((n) => _inTab(n, tab)).toList();
              if (visible.isEmpty || uid == null) {
                return const SizedBox.shrink();
              }
              if (visible.any((n) => !n.read)) {
                return TextButton(
                  onPressed: () => markAllNotificationsRead(
                    db: db,
                    uid: uid,
                    notifications: visible,
                  ),
                  child: Text(l10n.notificationsReadAll),
                );
              }
              return TextButton(
                key: const Key('notifications-clear-all'),
                onPressed: () => _clearAll(context, uid, visible),
                child: Text(l10n.notificationsClearAll),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: notifAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.wifi_off_outlined, size: 56, color: oc.icons),
                const SizedBox(height: 16),
                Text(
                  l10n.notificationsError,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: oc.secondaryText),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(notificationsProvider),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(l10n.retry),
                ),
              ],
            ),
          ),
        ),
        data: (all) {
          final clientUnread = all
              .where((n) => !n.read && _inTab(n, ActiveMode.client))
              .length;
          final providerUnread = all
              .where((n) => !n.read && _inTab(n, ActiveMode.provider))
              .length;
          final list = all.where((n) => _inTab(n, tab)).toList();

          return Column(
            children: [
              _AudienceTabs(
                selected: tab,
                clientUnread: clientUnread,
                providerUnread: providerUnread,
                onSelect: (m) => setState(() => _tab = m),
              ),
              Expanded(
                child: list.isEmpty
                    ? EmptyStateView(
                        icon: Icons.notifications_none_rounded,
                        title: l10n.notificationsEmpty,
                        message: l10n.notificationsEmptySubtitle,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: list.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1, indent: 72, endIndent: 16),
                        itemBuilder: (context, i) {
                          final notif = list[i];
                          final tile = _NotificationTile(
                            notification: notif,
                            uid: uid,
                            db: db,
                            onTap: () => _handleTap(context, notif, uid, ref),
                          );
                          if (uid == null) return tile;
                          // Swipe left to delete, as in Mail.
                          return Dismissible(
                            key: ValueKey('notif-${notif.id}'),
                            direction: DismissDirection.endToStart,
                            background: _DeleteBackground(
                              label: l10n.notificationDelete,
                            ),
                            onDismissed: (_) => deleteNotifications(
                              db: db,
                              uid: uid,
                              ids: [notif.id],
                            ),
                            child: tile,
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _clearAll(
    BuildContext context,
    String uid,
    List<AppNotification> visible,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final db = ref.read(firestoreProvider);
    final confirmed = await showConfirmSheet(
      context,
      title: l10n.notificationsClearTitle,
      message: l10n.notificationsClearBody,
      confirmLabel: l10n.notificationsClearCta,
      cancelLabel: l10n.cancel,
      destructive: true,
      confirmKey: const Key('notifications-clear-confirm'),
    );
    if (!confirmed) return;
    await deleteNotifications(db: db, uid: uid, ids: visible.map((n) => n.id));
  }

  Future<void> _handleTap(
    BuildContext context,
    AppNotification notif,
    String? uid,
    WidgetRef ref,
  ) async {
    if (uid != null && !notif.read) {
      unawaited(
        markNotificationRead(
          db: ref.read(firestoreProvider),
          uid: uid,
          notifId: notif.id,
        ),
      );
    }

    final messenger = ScaffoldMessenger.of(context);
    final goneText = AppLocalizations.of(context)!.notificationTargetGone;
    final goneColor = context.oc.error;
    final db = ref.read(firestoreProvider);
    final data = notificationData(notif);
    await openNotificationTarget(
      router: ref.read(routerProvider),
      data: data,
      currentMode: ref.read(activeModeProvider),
      switchMode: ref.read(authNotifierProvider.notifier).switchMode,
      targetExists: () => notificationTargetExistsForData(db: db, data: data),
      onGone: () => messenger.showSnackBar(
        SnackBar(content: Text(goneText), backgroundColor: goneColor),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Client / Provider segmented tabs
// ---------------------------------------------------------------------------

class _AudienceTabs extends StatelessWidget {
  const _AudienceTabs({
    required this.selected,
    required this.clientUnread,
    required this.providerUnread,
    required this.onSelect,
  });

  final ActiveMode selected;
  final int clientUnread;
  final int providerUnread;
  final ValueChanged<ActiveMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: CapsuleChoice<ActiveMode>(
        values: const [ActiveMode.client, ActiveMode.provider],
        selected: selected,
        onChanged: onSelect,
        segments: [
          CapsuleSegment(
            icon: Icons.person_outline_rounded,
            label: l10n.modeClient,
            badge: clientUnread,
            semanticLabel: clientUnread > 0
                ? '${l10n.modeClient}, ${l10n.notificationsUnreadCount(clientUnread)}'
                : null,
          ),
          CapsuleSegment(
            icon: Icons.handyman_outlined,
            label: l10n.modeProvider,
            badge: providerUnread,
            semanticLabel: providerUnread > 0
                ? '${l10n.modeProvider}, ${l10n.notificationsUnreadCount(providerUnread)}'
                : null,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Notification tile
// ---------------------------------------------------------------------------

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Container(
      color: oc.error,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.delete_outline_rounded, color: oc.onFill, size: 22),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: oc.onFill,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.uid,
    required this.db,
    required this.onTap,
  });

  final AppNotification notification;
  final String? uid;
  final dynamic db;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final isUnread = !notification.read;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: isUnread
            ? oc.primary.withValues(alpha: 0.04)
            : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon container
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _iconColor(
                  notification.type,
                  oc,
                ).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _notifIcon(notification.type),
                size: 22,
                color: _iconColor(notification.type, oc),
              ),
            ),
            const SizedBox(width: 12),
            // Text content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontWeight: isUnread
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isUnread)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: oc.primary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notification.body,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    date_utils.formatRelativeTime(notification.createdAt, l10n),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: oc.icons,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

IconData _notifIcon(String type) {
  return switch (type) {
    'booking_requested' => Icons.move_to_inbox_outlined,
    'booking_accepted' => Icons.check_circle_outline_rounded,
    'booking_rejected' => Icons.cancel_outlined,
    'booking_cancelled' => Icons.event_busy_outlined,
    'booking_in_progress' => Icons.play_circle_outline_rounded,
    'booking_done' => Icons.verified_outlined,
    'booking_reminder' => Icons.alarm_rounded,
    'new_message' => Icons.chat_bubble_outline_rounded,
    'review_received' => Icons.star_outline_rounded,
    'service_approved' => Icons.storefront_outlined,
    'service_rejected' => Icons.report_gmailerrorred_outlined,
    'provider_suspended' => Icons.block_rounded,
    _ => Icons.notifications_outlined,
  };
}

/// A booking notice wears its status color, as the pills do.
Color _iconColor(String type, OutalmaColors oc) {
  return switch (type) {
    'booking_requested' => bookingStatusColor(oc, BookingStatus.requested),
    'booking_accepted' => bookingStatusColor(oc, BookingStatus.accepted),
    'booking_rejected' => bookingStatusColor(oc, BookingStatus.rejected),
    'booking_cancelled' => bookingStatusColor(oc, BookingStatus.cancelled),
    'booking_in_progress' => bookingStatusColor(oc, BookingStatus.inProgress),
    'booking_done' => bookingStatusColor(oc, BookingStatus.done),
    'booking_reminder' || 'new_message' => oc.primary,
    'review_received' => oc.star,
    'service_approved' => oc.success,
    'service_rejected' || 'provider_suspended' => oc.error,
    _ => oc.icons,
  };
}
