import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_shell.dart';
import '../../app/app_theme.dart';
import '../shared/gender_icon.dart';
import '../shared/mode_badge.dart';
import '../../app/router.dart';
import '../shared/service_title.dart';
import '../shared/schedule_label.dart';
import '../../application/service/service_providers.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../application/booking/booking_providers.dart';
import '../../application/chat/chat_providers.dart';
import '../../application/provider/provider_providers.dart';
import '../../application/user/public_profile_providers.dart';
import '../../core/utils/date_utils.dart' as date_utils;
import '../../domain/enums/booking_status.dart';
import '../../domain/models/chat.dart';
import '../../domain/enums/message_type.dart';
import '../../domain/models/chat_message.dart';
import '../shared/user_avatar.dart';
import '../shared/soft_top_edge.dart';
import '../shared/large_title_app_bar.dart';
import '../shared/scroll_fold.dart';

// ---------------------------------------------------------------------------
// Combined booking-status map: avoids N+1 Firestore reads in the chat list.
// Merges the user's customer bookings and provider bookings (both already
// subscribed upstream) into a single bookingId → BookingStatus lookup.
// ---------------------------------------------------------------------------
final _bookingStatusMapProvider = Provider<Map<String, BookingStatus>>((ref) {
  final customerBookings =
      ref.watch(customerBookingsProvider).valueOrNull ?? [];
  final providerBookings =
      ref.watch(providerBookingHistoryProvider).valueOrNull ?? [];
  return {
    for (final b in [...customerBookings, ...providerBookings]) b.id: b.status,
  };
});

class ChatsListPage extends ConsumerStatefulWidget {
  const ChatsListPage({super.key});

  @override
  ConsumerState<ChatsListPage> createState() => _ChatsListPageState();
}

class _ChatsListPageState extends ConsumerState<ChatsListPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final chatsAsync = ref.watch(chatsForModeProvider);

    final tabBar = TabBar(
      controller: _tabController,
      tabs: [
        Tab(text: l10n.chatTabActive),
        Tab(text: l10n.chatTabDone),
      ],
    );
    return Scaffold(
      backgroundColor: oc.background,
      // The tabs fold on scroll down and come back on scroll up, like the tab bar.
      body: ScrollFold(
        builder: (context, fold) => NestedScrollView(
          controller: fold.outer,
          headerSliverBuilder: (context, _) => [
            LargeTitleSliverAppBar(
              title: l10n.messagesTitle,
              actions: const [
                ModeBadge(),
                BellIconButton(),
                SizedBox(width: 4),
              ],
              bottom: tabBar,
              bottomReveal: fold.reveal,
            ),
          ],
          body: SoftTopEdge(
            overlap: fold.cover(
              LargeTitleSliverAppBar.foldedHeight(
                context,
                bottomHeight: tabBar.preferredSize.height * fold.reveal,
              ),
            ),
            child: chatsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.chatLoadError,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                    ),
                    TextButton(
                      onPressed: () => ref.invalidate(chatsForModeProvider),
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              ),
              data: (chats) {
                if (chats.isEmpty) return const _EmptyChats();
                return TabBarView(
                  controller: _tabController,
                  children: [
                    _ChatListFiltered(chats: chats, activeOnly: true),
                    _ChatListFiltered(chats: chats, activeOnly: false),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Filtered chat list: splits by booking status
// ---------------------------------------------------------------------------

class _ChatListFiltered extends ConsumerWidget {
  const _ChatListFiltered({required this.chats, required this.activeOnly});

  final List<Chat> chats;
  final bool activeOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Single map lookup: no per-chat Firestore subscriptions.
    final statusMap = ref.watch(_bookingStatusMapProvider);
    final filtered = chats.where((chat) {
      final status = statusMap[chat.bookingId];
      if (status == null) {
        return activeOnly; // not loaded yet → show in active tab
      }
      final isActive =
          status == BookingStatus.accepted ||
          status == BookingStatus.inProgress ||
          status == BookingStatus.requested;
      return activeOnly ? isActive : !isActive;
    }).toList();

    if (filtered.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      return Center(
        child: Text(
          activeOnly ? l10n.chatActiveEmpty : l10n.chatDoneEmpty,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: context.oc.secondaryText),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.only(
        top: 8,
        bottom: 8 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: filtered.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 1, indent: 80, endIndent: 0),
      itemBuilder: (context, i) => _ChatTile(chat: filtered[i]),
    );
  }
}

// ---------------------------------------------------------------------------
// Chat tile
// ---------------------------------------------------------------------------

class _ChatTile extends ConsumerWidget {
  const _ChatTile({required this.chat});

  final Chat chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final authState = ref.watch(authNotifierProvider).valueOrNull;
    final myUid = authState is AuthAuthenticated ? authState.user.id : null;

    final messagesAsync = ref.watch(chatMessagesProvider(chat.id));
    final lastMsg = messagesAsync.valueOrNull?.lastOrNull;

    final unread = ref.watch(unreadInChatProvider(chat.id));
    final hasUnread = unread > 0;
    // Which booking this is: two bookings with the same person must not look
    // alike here when the chat header tells them apart.
    final booking = ref
        .watch(bookingDetailProvider(chat.bookingId))
        .valueOrNull;
    final serviceTitle = booking == null
        ? null
        : ref.watch(serviceDetailProvider(booking.serviceId)).titleOrNull(l10n);
    final context2 = [
      ?serviceTitle,
      if (booking?.scheduledAt != null)
        formatScheduleShort(booking!.scheduledAt!, l10n.localeName),
    ].join(' · ');

    final otherUid = chat.participantIds.firstWhere(
      (id) => id != myUid,
      orElse: () => '',
    );
    final otherUserAsync = otherUid.isNotEmpty
        ? ref.watch(publicProfileByIdProvider(otherUid))
        : null;
    final otherUser = otherUserAsync?.valueOrNull;

    return InkWell(
      onTap: () => context.push(AppRoutes.chat(chat.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            UserAvatar(
              displayName: otherUser?.displayName ?? '',
              photoPath: otherUser?.photoPath,
              avatarId: otherUser?.avatarId,
              radius: 26,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          otherUser?.displayName ?? l10n.chatConversation,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (chat.providerId == otherUid) ...[
                        const SizedBox(width: 4),
                        // Same pictogram as the other 5 surfaces, same rule:
                        // nothing at all for an unknown gender.
                        GenderIcon(gender: otherUser?.gender, size: 14),
                      ],
                      const Spacer(),
                      if (chat.lastMessageAt != null)
                        Text(
                          date_utils.formatRelativeTime(
                            chat.lastMessageAt!,
                            AppLocalizations.of(context)!,
                          ),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: hasUnread ? oc.primary : oc.icons,
                                fontWeight: hasUnread
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                fontSize: 12,
                              ),
                        ),
                    ],
                  ),
                  if (context2.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      context2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: oc.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: _LastMessagePreview(
                          message: lastMsg,
                          myUid: myUid,
                          hasUnread: hasUnread,
                        ),
                      ),
                      if (hasUnread)
                        Container(
                          key: const Key('chat-unread-count'),
                          constraints: const BoxConstraints(minWidth: 20),
                          height: 20,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: oc.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: oc.onFill,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                    ],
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
// Last message preview
// ---------------------------------------------------------------------------

class _LastMessagePreview extends StatelessWidget {
  const _LastMessagePreview({
    required this.message,
    required this.myUid,
    required this.hasUnread,
  });

  final ChatMessage? message;
  final String? myUid;
  final bool hasUnread;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    if (message == null) {
      return Text(
        l10n.chatStartConversation,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: oc.secondaryText,
          fontStyle: FontStyle.italic,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    final isMe = message!.senderId == myUid;
    final prefix = isMe ? l10n.chatYou : '';
    // A voice note or a caption-less photo has no text: showing an empty preview
    // leaves the line blank, which is worst for a vocal-first audience. Fall back
    // to a typed label so every conversation reads in the list.
    final String body;
    switch (message!.type) {
      case MessageType.voice:
        body = l10n.bookingVoiceMessageLabel;
      case MessageType.image:
        final caption = message!.text;
        body = (caption != null && caption.isNotEmpty)
            ? caption
            : l10n.chatPhotoMessageLabel;
      case MessageType.text:
      case MessageType.system:
        body = message!.text ?? '';
    }

    return Text(
      '$prefix$body',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: hasUnread ? oc.primaryText : oc.secondaryText,
        fontWeight: hasUnread ? FontWeight.w500 : FontWeight.w400,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyChats extends StatelessWidget {
  const _EmptyChats();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline_rounded, size: 64, color: oc.icons),
            const SizedBox(height: 16),
            Text(l10n.chatEmpty, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Text(
              l10n.chatEmptySubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
            ),
          ],
        ),
      ),
    );
  }
}
