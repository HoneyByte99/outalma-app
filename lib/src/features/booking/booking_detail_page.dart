import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../application/booking/booking_actions.dart';
import '../../application/booking/booking_providers.dart';
import '../../application/phone_share/phone_share_providers.dart';
import '../../application/review/review_providers.dart';
import '../../application/service/service_providers.dart';
import '../../application/user/public_profile_providers.dart';
import '../../domain/review/review_window.dart';
import '../../domain/booking/service_time.dart';
import '../../domain/booking/start_window.dart';
import '../../domain/enums/booking_status.dart';
import '../../domain/models/booking.dart';
import '../../domain/models/phone_share.dart';
import '../../domain/models/service.dart';
import '../../core/utils/date_utils.dart' as date_utils;
import '../../core/utils/format_utils.dart';
import '../../domain/utils/distance.dart';
import '../review/rating_summary.dart';
import '../review/review_form_page.dart';
import '../profile/change_phone_sheet.dart';
import '../shared/empty_state_view.dart';
import '../shared/service_title.dart';
import '../shared/booking_status_pill.dart';
import '../shared/gender_icon.dart';
import '../shared/maps_launcher.dart';
import '../shared/confirm_sheet.dart';
import '../shared/glass_footer.dart';
import '../shared/schedule_label.dart';
import '../shared/user_avatar.dart';
import '../shared/voice_message_player.dart';

/// Cancel an accepted/in-progress booking with an optional reason.
Future<void> _confirmCancelBooking(
  BuildContext context,
  WidgetRef ref,
  Booking booking,
) async {
  final l10n = AppLocalizations.of(context)!;
  final oc = context.oc;
  final messenger = ScaffoldMessenger.of(context);
  final reason = await showTextSheet(
    context,
    title: l10n.bookingCancelAcceptedTitle,
    message: l10n.bookingCancelAcceptedContent,
    confirmLabel: l10n.bookingCancelYes,
    cancelLabel: l10n.bookingBack,
    destructive: true,
    field: SheetField(hint: l10n.bookingCancelReasonHint),
  );
  if (reason == null) return;
  try {
    await ref
        .read(cancelBookingUseCaseProvider)
        .call(booking.id, reason: reason);
  } catch (_) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.errorGeneral), backgroundColor: oc.error),
    );
  }
}

class BookingDetailPage extends ConsumerWidget {
  const BookingDetailPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingAsync = ref.watch(bookingDetailProvider(bookingId));

    return bookingAsync.when(
      loading: () => const _DetailLoading(),
      error: (_, __) => _DetailError(
        onRetry: () => ref.invalidate(bookingDetailProvider(bookingId)),
      ),
      data: (booking) {
        if (booking == null) return const _DetailError();
        return _DetailContent(booking: booking);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Content
// ---------------------------------------------------------------------------

class _DetailContent extends ConsumerWidget {
  const _DetailContent({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final locale = Localizations.localeOf(context).toString();
    final serviceAsync = ref.watch(serviceDetailProvider(booking.serviceId));
    final serviceTitle = serviceAsync.titleOr(l10n);

    final authState = ref.watch(authNotifierProvider).valueOrNull;
    final uid = authState is AuthAuthenticated ? authState.user.id : null;

    // Bottom bar logic: mutually exclusive based on role + status.
    Widget? bottomBar;
    if (uid == booking.providerId) {
      if (booking.status == BookingStatus.requested) {
        bottomBar = _ProviderActionBar(booking: booking);
      } else if (booking.status == BookingStatus.accepted) {
        bottomBar = _MarkInProgressBar(booking: booking);
      }
    } else if (uid == booking.customerId) {
      if (booking.status == BookingStatus.requested) {
        bottomBar = _CancelBookingBar(booking: booking);
      } else if (booking.status == BookingStatus.inProgress) {
        bottomBar = _ConfirmDoneBar(booking: booking);
      }
    }

    // The "other" participant we can report
    final otherUid = uid == booking.customerId
        ? booking.providerId
        : booking.customerId;

    // Either participant may cancel an accepted / in-progress booking (with a
    // reason). 'requested' keeps its existing flow (provider accept/reject,
    // customer cancel bar).
    final isParticipant =
        uid == booking.customerId || uid == booking.providerId;
    final canCancelAfterAccept =
        isParticipant &&
        (booking.status == BookingStatus.accepted ||
            booking.status == BookingStatus.inProgress);

    return Scaffold(
      backgroundColor: oc.background,
      appBar: AppBar(
        title: Text(l10n.bookingDetailTitle),
        actions: [
          if (canCancelAfterAccept)
            IconButton(
              icon: const Icon(Icons.cancel_outlined, size: 20),
              tooltip: l10n.bookingCancelAcceptedTitle,
              onPressed: () => _confirmCancelBooking(context, ref, booking),
            ),
          if (otherUid.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.flag_outlined, size: 20),
              tooltip: l10n.bookingReport,
              onPressed: () =>
                  context.push(AppRoutes.report(type: 'user', id: otherUid)),
            ),
        ],
      ),
      bottomNavigationBar: bottomBar,
      // The content runs under the glass footer; extendBody adds its height
      // to the body's bottom padding.
      extendBody: true,
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // ---- Where the booking stands, and what comes next ----
            _StatusHeader(
              booking: booking,
              asProvider: uid == booking.providerId,
            ),
            const SizedBox(height: 16),

            // ---- Provider link (client viewing their provider) ----
            if (uid == booking.customerId) ...[
              _ProviderLink(providerId: booking.providerId),
              const SizedBox(height: 16),
            ],

            // ---- Client summary (provider viewing their client) ----
            if (uid == booking.providerId) ...[
              _ClientSummary(clientId: booking.customerId),
              const SizedBox(height: 16),
            ],

            // ---- Service info ----
            _Section(
              title: l10n.bookingService,
              child: _InfoRow(
                icon: Icons.home_repair_service_outlined,
                label: serviceTitle,
              ),
            ),
            const SizedBox(height: 16),

            // ---- Request message ----
            _Section(
              title: l10n.bookingMessage,
              child: Text(
                booking.requestMessage.isNotEmpty
                    ? booking.requestMessage
                    : l10n.bookingNoMessage,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: oc.secondaryText,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ---- Voice message (client's recorded note) ----
            if (booking.audioMessageUrl != null &&
                booking.audioMessageUrl!.isNotEmpty) ...[
              _Section(
                title: l10n.bookingVoiceMessage,
                child: VoiceMessagePlayer(url: booking.audioMessageUrl!),
              ),
              const SizedBox(height: 16),
            ],

            // ---- Schedule ----
            if (booking.scheduledAt != null) ...[
              _Section(
                title: l10n.bookingSchedule,
                child: _InfoRow(
                  icon: Icons.calendar_today_outlined,
                  label: formatSchedule(
                    booking.scheduledAt!,
                    locale,
                    l10n.serviceTimeZoneHint,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ] else if (booking.schedule != null) ...[
              _Section(
                title: l10n.bookingSchedule,
                child: _InfoRow(
                  icon: Icons.calendar_today_outlined,
                  label:
                      booking.schedule!['description'] as String? ??
                      l10n.bookingScheduleUnspecified,
                ),
              ),
              const SizedBox(height: 16),
            ],

            // ---- Address ----
            if (booking.addressSnapshot != null) ...[
              _AddressSection(
                booking: booking,
                service: serviceAsync.valueOrNull,
                asProvider: uid == booking.providerId,
              ),
              const SizedBox(height: 16),
            ],

            // ---- Contact unlock ----
            if (booking.status == BookingStatus.accepted ||
                booking.status == BookingStatus.inProgress ||
                booking.status == BookingStatus.done) ...[
              _ContactSection(
                bookingId: booking.id,
                status: booking.status,
                otherParticipantId: uid == booking.customerId
                    ? booking.providerId
                    : booking.customerId,
                currentUid: uid,
              ),
              const SizedBox(height: 16),
            ],

            // ---- Review CTA (when done and not yet reviewed) ----
            if (booking.status == BookingStatus.done) ...[
              _ReviewSection(booking: booking),
              const SizedBox(height: 16),
            ],

            // ---- Chat CTA (when chat is unlocked) ----
            // Secondary whenever the screen has its own next step.
            if (booking.chatId != null &&
                (booking.status == BookingStatus.accepted ||
                    booking.status == BookingStatus.inProgress ||
                    booking.status == BookingStatus.done)) ...[
              _ChatButton(
                chatId: booking.chatId!,
                dominant:
                    bottomBar == null && booking.status != BookingStatus.done,
              ),
              const SizedBox(height: 16),
            ],

            // ---- Status timeline ----
            _Section(
              title: l10n.bookingTimeline,
              child: _StatusTimeline(booking: booking),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Provider link: tappable card opening the public provider profile
// ---------------------------------------------------------------------------

class _ProviderLink extends ConsumerWidget {
  const _ProviderLink({required this.providerId});

  final String providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final provider = ref
        .watch(publicProfileByIdProvider(providerId))
        .valueOrNull;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push(AppRoutes.providerProfile(providerId)),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: oc.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: oc.border),
        ),
        child: Row(
          children: [
            UserAvatar(
              displayName: provider?.displayName ?? '',
              photoPath: provider?.photoPath,
              avatarId: provider?.avatarId,
              radius: 24,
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
                          provider?.displayName ?? '-',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Same pictogram as the catalogue card and the service
                      // detail, same rule: nothing at all for an unknown gender.
                      GenderIcon(gender: provider?.gender, size: 14),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.bookingViewProviderProfile,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: oc.primary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: oc.icons, size: 22),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Client summary: trust card shown to the provider. There is no public client
// profile (by design); the card is tappable and opens the client's received
// reviews so the provider can judge them before accepting.
// ---------------------------------------------------------------------------

class _ClientSummary extends ConsumerWidget {
  const _ClientSummary({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final client = ref.watch(publicProfileByIdProvider(clientId)).valueOrNull;

    // Tappable trust card: opens the client's reviews so the provider can
    // judge them (e.g. before accepting a request).
    return Material(
      color: oc.cardSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () =>
            context.push(AppRoutes.userReviews(clientId, asProvider: false)),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: oc.border),
          ),
          child: Row(
            children: [
              UserAvatar(
                displayName: client?.displayName ?? '',
                photoPath: client?.photoPath,
                avatarId: client?.avatarId,
                radius: 24,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client?.displayName ?? '-',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.bookingViewClientReviews,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: oc.primary),
                    ),
                    const SizedBox(height: 6),
                    RatingSummary(
                      userId: clientId,
                      source: RatingSource.client,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: oc.icons, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Contact unlock section
// ---------------------------------------------------------------------------

class _ContactSection extends ConsumerWidget {
  const _ContactSection({
    required this.bookingId,
    required this.status,
    required this.otherParticipantId,
    required this.currentUid,
  });

  final String bookingId;
  final BookingStatus status;
  final String otherParticipantId;
  final String? currentUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final text = Theme.of(context).textTheme;
    final otherShareAsync = ref.watch(
      phoneShareProvider((bookingId: bookingId, uid: otherParticipantId)),
    );
    final myShareAsync = currentUid == null
        ? const AsyncValue<PhoneShare?>.data(null)
        : ref.watch(
            phoneShareProvider((bookingId: bookingId, uid: currentUid!)),
          );

    // Current user's phone from auth state
    final authState = ref.watch(authNotifierProvider).valueOrNull;
    final myPhone = authState is AuthAuthenticated
        ? authState.user.phoneE164
        : null;

    // Lines name the other person by first name, so nobody wonders whose
    // number a line is about.
    final otherName = ref
        .watch(publicProfileByIdProvider(otherParticipantId))
        .valueOrNull
        ?.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .first;
    final name = (otherName == null || otherName.isEmpty)
        ? l10n.bookingOtherPartyFallback
        : otherName;
    // Sharing a number only makes sense while the booking is still live.
    final canShare =
        status == BookingStatus.accepted || status == BookingStatus.inProgress;

    // Wait for both lines so the card does not jump once loaded.
    if (otherShareAsync.isLoading || myShareAsync.isLoading) {
      return const SizedBox.shrink();
    }
    final otherShare = otherShareAsync.valueOrNull;
    final hasShared = myShareAsync.valueOrNull != null;
    return Builder(
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: oc.cardSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: oc.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.bookingContact,
                style: text.labelMedium?.copyWith(
                  color: oc.secondaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),

              // Other participant's phone: once shared, it is tap-to-call and
              // tap-to-WhatsApp (M4). For the target audience the call/WhatsApp
              // is the main channel, so the number must never be inert text.
              if (otherShare != null) ...[
                Text(
                  l10n.bookingOtherPhoneLabel(name),
                  style: text.bodySmall?.copyWith(color: oc.secondaryText),
                ),
                const SizedBox(height: 4),
                _CallablePhone(phone: otherShare.phone),
              ] else
                Row(
                  children: [
                    Icon(Icons.phone_outlined, size: 18, color: oc.icons),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.bookingOtherPhoneNotShared(name),
                        style: text.bodyMedium?.copyWith(
                          color: oc.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),

              // Own phone: withdraw at any time, share only while live.
              if (hasShared) ...[
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 4),
                _OwnPhoneShared(
                  bookingId: bookingId,
                  uid: currentUid!,
                  name: name,
                ),
              ] else if (canShare && myPhone != null) ...[
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 12),
                _SharePhoneButton(
                  bookingId: bookingId,
                  uid: currentUid!,
                  phone: myPhone,
                  name: name,
                ),
              ] else if (canShare && myPhone == null) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.bookingAddPhoneInProfile,
                  style: text.bodySmall?.copyWith(color: oc.secondaryText),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('booking-add-phone'),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    if (await showChangePhoneSheet(context)) {
                      messenger.showSnackBar(
                        SnackBar(content: Text(l10n.phoneChangeSaved)),
                      );
                    }
                  },
                  icon: const Icon(Icons.add_call, size: 18),
                  label: Text(l10n.bookingAddPhoneAction),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// The user's own number is shared: say with whom, and offer to stop.
class _OwnPhoneShared extends ConsumerStatefulWidget {
  const _OwnPhoneShared({
    required this.bookingId,
    required this.uid,
    required this.name,
  });

  final String bookingId;
  final String uid;
  final String name;

  @override
  ConsumerState<_OwnPhoneShared> createState() => _OwnPhoneSharedState();
}

class _OwnPhoneSharedState extends ConsumerState<_OwnPhoneShared> {
  bool _busy = false;

  Future<void> _withdraw() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final errorColor = context.oc.error;
    setState(() => _busy = true);
    try {
      await ref
          .read(phoneShareRepositoryProvider)
          .withdraw(bookingId: widget.bookingId, uid: widget.uid);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.bookingPhoneUnshared)),
      );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.bookingUnsharePhoneError),
          backgroundColor: errorColor,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Row(
      children: [
        Icon(Icons.check_circle_outline_rounded, size: 16, color: oc.success),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n.bookingPhoneSharedWith(widget.name),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: oc.primaryText),
          ),
        ),
        TextButton(
          key: const Key('booking-stop-sharing-phone'),
          onPressed: _busy ? null : _withdraw,
          child: Text(l10n.bookingStopSharingPhone),
        ),
      ],
    );
  }
}

/// A shared phone number rendered as a one-tap call plus a WhatsApp shortcut
/// (M4). Tapping the number dials it; if no dialer can open, the number is
/// copied to the clipboard so it is never a dead end.
class _CallablePhone extends StatelessWidget {
  const _CallablePhone({required this.phone});

  final String phone;

  /// WhatsApp wants digits only (no +, spaces or dashes) in a wa.me link.
  String get _whatsappDigits => phone.replaceAll(RegExp(r'[^0-9]'), '');

  Future<void> _call(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
      if (!launched) throw Exception('dialer unavailable');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: phone));
      messenger.showSnackBar(SnackBar(content: Text(l10n.bookingPhoneCopied)));
    }
  }

  Future<void> _whatsapp(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final launched = await launchUrl(
        Uri.parse('https://wa.me/$_whatsappDigits'),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) throw Exception('whatsapp unavailable');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: phone));
      messenger.showSnackBar(SnackBar(content: Text(l10n.bookingPhoneCopied)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: l10n.bookingCallAction,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _call(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: oc.primary.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.phone, size: 18, color: oc.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        formatPhoneForDisplay(phone),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: oc.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        TextButton(
          key: const Key('booking-whatsapp'),
          onPressed: () => _whatsapp(context),
          child: Text(l10n.bookingWhatsappAction),
        ),
      ],
    );
  }
}

class _SharePhoneButton extends ConsumerStatefulWidget {
  const _SharePhoneButton({
    required this.bookingId,
    required this.uid,
    required this.phone,
    required this.name,
  });

  final String bookingId;
  final String uid;
  final String phone;
  final String name;

  @override
  ConsumerState<_SharePhoneButton> createState() => _SharePhoneButtonState();
}

class _SharePhoneButtonState extends ConsumerState<_SharePhoneButton> {
  bool _sharing = false;

  Future<void> _share() async {
    final errMsg = AppLocalizations.of(context)!.bookingSharePhoneError;
    // A personal number leaves only once the user has seen what is shared.
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showConfirmSheet(
      context,
      title: l10n.bookingSharePhoneTitle,
      message: l10n.bookingSharePhoneBody(
        widget.name,
        // Kept on one line: a number split across lines misreads.
        formatPhoneForDisplay(widget.phone).replaceAll(' ', '\u00a0'),
      ),
      confirmLabel: l10n.bookingSharePhoneConfirm,
      cancelLabel: l10n.cancel,
      confirmKey: const Key('booking-share-phone-confirm'),
    );
    if (!confirmed || !mounted) return;
    setState(() => _sharing = true);
    try {
      await ref
          .read(phoneShareRepositoryProvider)
          .share(
            bookingId: widget.bookingId,
            uid: widget.uid,
            phone: widget.phone,
          );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errMsg), backgroundColor: context.oc.error),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const Key('booking-share-phone'),
        onPressed: _sharing ? null : _share,
        icon: _sharing
            ? SizedBox(
                height: 14,
                width: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: oc.primary,
                ),
              )
            : const Icon(Icons.phone_outlined, size: 18),
        label: Text(l10n.bookingSharePhoneWith(widget.name)),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chat CTA
// ---------------------------------------------------------------------------

class _ChatButton extends StatelessWidget {
  const _ChatButton({required this.chatId, required this.dominant});

  final String chatId;
  final bool dominant;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    void open() => context.push(AppRoutes.chat(chatId));
    const icon = Icon(Icons.chat_bubble_outline_rounded, size: 18);
    final label = Text(l10n.bookingOpenChat);
    return dominant
        ? ElevatedButton.icon(
            key: const Key('booking-open-chat'),
            onPressed: open,
            icon: icon,
            label: label,
          )
        : OutlinedButton.icon(
            key: const Key('booking-open-chat'),
            onPressed: open,
            icon: icon,
            label: label,
          );
  }
}

// ---------------------------------------------------------------------------
// Review section: the review given, shown back; else the way to leave one
// while the window is open.
// ---------------------------------------------------------------------------

class _ReviewSection extends ConsumerWidget {
  const _ReviewSection({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final text = Theme.of(context).textTheme;
    final mine = ref.watch(myReviewForBookingProvider(booking.id));

    return mine.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (review) {
        if (review != null) {
          return Container(
            key: const Key('booking-my-review'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: oc.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: oc.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.bookingYourReview,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: oc.success,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.bookingReviewSent,
                      style: text.bodySmall?.copyWith(color: oc.success),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: List.generate(
                    5,
                    (i) => Icon(
                      i < review.rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 20,
                      color: i < review.rating ? oc.star : oc.border,
                    ),
                  ),
                ),
                if (review.comment != null && review.comment!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    review.comment!,
                    style: text.bodyMedium?.copyWith(color: oc.primaryText),
                  ),
                ],
              ],
            ),
          );
        }

        if (!canReviewBooking(booking, DateTime.now())) {
          return Text(
            l10n.reviewClosed,
            style: text.bodySmall?.copyWith(color: oc.secondaryText),
          );
        }

        return ElevatedButton.icon(
          onPressed: () => showReviewSheet(context, booking.id),
          icon: const Icon(Icons.star_outline_rounded, size: 18),
          label: Text(l10n.bookingLeaveReview),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Status timeline
// ---------------------------------------------------------------------------

class _StatusTimeline extends StatelessWidget {
  const _StatusTimeline({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final events = _buildEvents(l10n);

    return Column(
      children: events.asMap().entries.map((entry) {
        final isLast = entry.key == events.length - 1;
        final (label, date, isActive, note) = entry.value;
        return _TimelineRow(
          label: label,
          date: date,
          isActive: isActive,
          note: note,
          showLine: !isLast,
        );
      }).toList(),
    );
  }

  /// Label, date, reached, and the reason given when there is one.
  List<(String, DateTime?, bool, String?)> _buildEvents(AppLocalizations l10n) {
    return [
      (l10n.timelineRequestSent, booking.createdAt, true, null),
      if (booking.acceptedAt != null)
        (l10n.timelineAccepted, booking.acceptedAt, true, null),
      if (booking.rejectedAt != null)
        (l10n.timelineRejected, booking.rejectedAt, true, booking.rejectReason),
      if (booking.startedAt != null)
        (l10n.timelineInProgress, booking.startedAt, true, null),
      if (booking.cancelledAt != null)
        booking.expired
            ? (l10n.timelineExpired, booking.cancelledAt, true, null)
            : booking.serviceRemoved
            ? (l10n.timelineServiceRemoved, booking.cancelledAt, true, null)
            : (
                l10n.timelineCancelled,
                booking.cancelledAt,
                true,
                booking.cancelReason,
              ),
      if (booking.doneAt != null)
        (
          booking.autoClosed ? l10n.timelineAutoClosed : l10n.timelineDone,
          booking.doneAt,
          true,
          null,
        ),
      // Future milestone
      if (booking.status == BookingStatus.requested)
        (l10n.timelinePendingResponse, null, false, null),
      if (booking.status == BookingStatus.accepted)
        (l10n.timelineUpcoming, null, false, null),
    ];
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.label,
    required this.date,
    required this.isActive,
    required this.showLine,
    this.note,
  });

  final String label;
  final DateTime? date;
  final bool isActive;
  final bool showLine;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final color = isActive ? oc.primary : oc.border;
    final dateLabel = date != null
        ? date_utils.formatAbsoluteDateTime(
            date!,
            AppLocalizations.of(context)!.localeName,
          )
        : '';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Dot + line
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isActive ? color : Colors.transparent,
                    border: Border.all(color: color, width: 2),
                  ),
                ),
                if (showLine)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: oc.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Label + date
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                      color: isActive ? oc.primaryText : oc.secondaryText,
                    ),
                  ),
                  if (dateLabel.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      dateLabel,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                    ),
                  ],
                  if (note != null && note!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '« ${note!.trim()} »',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: oc.primaryText,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared section widget
// ---------------------------------------------------------------------------

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: oc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: oc.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: oc.secondaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: context.oc.secondaryText),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Status header: the status pill and the next step, for this viewer
// ---------------------------------------------------------------------------

bool _slotPassed(Booking booking) {
  final at = booking.scheduledAt;
  return at != null && !at.isAfter(DateTime.now());
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.booking, required this.asProvider});

  final Booking booking;
  final bool asProvider;

  /// Who cancelled, said from the reader's side.
  String _cancelledLine(AppLocalizations l10n) {
    final by = booking.cancelledBy;
    final me = asProvider ? booking.providerId : booking.customerId;
    if (by == null) return l10n.statusLineCancelled;
    if (by == me) return l10n.statusLineCancelledByYou;
    if (by == booking.customerId) return l10n.statusLineCancelledByClient;
    if (by == booking.providerId) return l10n.statusLineCancelledByProvider;
    return l10n.statusLineCancelled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final line = switch (booking.status) {
      BookingStatus.requested => switch ((asProvider, _slotPassed(booking))) {
        (true, true) => l10n.statusLineRequestedProviderLate,
        (true, false) => l10n.statusLineRequestedProvider,
        (false, true) => l10n.statusLineRequestedLate,
        (false, false) => l10n.statusLineRequested,
      },
      BookingStatus.accepted =>
        asProvider ? l10n.statusLineAcceptedProvider : l10n.statusLineAccepted,
      BookingStatus.inProgress =>
        asProvider
            ? l10n.statusLineInProgressProvider
            : l10n.statusLineInProgress,
      BookingStatus.done =>
        booking.autoClosed ? l10n.timelineAutoClosed : l10n.statusLineDone,
      BookingStatus.rejected =>
        asProvider ? l10n.statusLineRejectedProvider : l10n.statusLineRejected,
      BookingStatus.cancelled =>
        booking.expired
            ? l10n.statusLineExpired
            : booking.serviceRemoved
            ? (asProvider
                  ? l10n.statusLineServiceRemovedProvider
                  : l10n.statusLineServiceRemoved)
            : _cancelledLine(l10n),
      BookingStatus.unknown => null,
    };
    return Column(
      key: const Key('booking-status-header'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BookingStatusPill.of(booking),
        if (line != null) ...[
          const SizedBox(height: 8),
          Text(
            line,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: oc.primaryText,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Address section (with optional distance + directions)
// ---------------------------------------------------------------------------

class _AddressSection extends StatelessWidget {
  const _AddressSection({
    required this.booking,
    required this.service,
    required this.asProvider,
  });

  final Booking booking;
  final Service? service;

  /// The service happens at the client's address: the distance and the way
  /// there only mean something to the provider.
  final bool asProvider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final snapshot = booking.addressSnapshot;
    final address =
        (snapshot?['address'] as String?) ?? l10n.bookingAddressUnspecified;

    final lat = (snapshot?['lat'] as num?)?.toDouble();
    final lng = (snapshot?['lng'] as num?)?.toDouble();
    final hasCoords = lat != null && lng != null;

    final canShowDirections =
        asProvider &&
        hasCoords &&
        (booking.status == BookingStatus.accepted ||
            booking.status == BookingStatus.inProgress ||
            booking.status == BookingStatus.done);

    String? distanceLabel;
    if (asProvider &&
        hasCoords &&
        service != null &&
        service!.serviceZones.isNotEmpty) {
      final closest = closestZoneKm(service!.serviceZones, lat, lng);
      if (closest != null) {
        // Rounded by the shared helper, so this screen and the service card
        // cannot drift apart on how a distance reads.
        distanceLabel = l10n.bookingDistanceEstimate(
          formatDistanceKm(closest.km),
        );
      }
    }

    return _Section(
      title: l10n.bookingAddress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow(icon: Icons.location_on_outlined, label: address),
          if (distanceLabel != null) ...[
            const SizedBox(height: 6),
            _InfoRow(icon: Icons.straighten_outlined, label: distanceLabel),
          ],
          if (canShowDirections) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => openDirections(
                  context,
                  destLat: lat,
                  destLng: lng,
                  destLabel: address,
                ),
                icon: const Icon(Icons.directions_outlined, size: 18),
                label: Text(l10n.bookingOpenDirections),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Provider accept / reject bottom bar
// ---------------------------------------------------------------------------

class _ProviderActionBar extends ConsumerStatefulWidget {
  const _ProviderActionBar({required this.booking});

  final Booking booking;

  @override
  ConsumerState<_ProviderActionBar> createState() => _ProviderActionBarState();
}

class _ProviderActionBarState extends ConsumerState<_ProviderActionBar> {
  bool _loadingAccept = false;
  bool _loadingReject = false;

  Future<void> _accept() async {
    final acceptedMsg = AppLocalizations.of(context)!.bookingAccepted;
    final acceptErrMsg = AppLocalizations.of(context)!.bookingAcceptError;
    setState(() => _loadingAccept = true);
    try {
      await ref.read(acceptBookingUseCaseProvider).call(widget.booking.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(acceptedMsg)));
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.message == 'booking_expired'
                  ? AppLocalizations.of(context)!.bookingAcceptExpired
                  : e.message ?? acceptErrMsg,
            ),
            backgroundColor: context.oc.error,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(acceptErrMsg),
            backgroundColor: context.oc.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingAccept = false);
    }
  }

  Future<void> _reject() async {
    final l10n = AppLocalizations.of(context)!;
    final rejectedMsg = l10n.bookingRejected;
    final rejectErrMsg = l10n.bookingRejectError;
    final reason = await showTextSheet(
      context,
      title: l10n.bookingRejectTitle,
      message: l10n.bookingRejectContent,
      confirmLabel: l10n.bookingReject,
      cancelLabel: l10n.bookingBack,
      destructive: true,
      field: SheetField(hint: l10n.bookingRejectReasonHint),
      confirmKey: const Key('booking-reject-confirm'),
    );
    if (reason == null || !mounted) return;
    setState(() => _loadingReject = true);
    try {
      await ref
          .read(rejectBookingUseCaseProvider)
          .call(widget.booking.id, reason: reason);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(rejectedMsg)));
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message ?? rejectErrMsg),
            backgroundColor: context.oc.error,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(rejectErrMsg),
            backgroundColor: context.oc.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingReject = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final busy = _loadingAccept || _loadingReject;
    // Past its slot a request can only be declined; the server expires it.
    final slotPassed = _slotPassed(widget.booking);

    return GlassFooter(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (slotPassed) ...[
            Text(
              l10n.bookingAcceptExpired,
              key: const Key('booking-slot-passed'),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : _reject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: oc.error,
                    side: BorderSide(color: oc.error),
                  ),
                  child: _loadingReject
                      ? SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: oc.error,
                          ),
                        )
                      : Text(l10n.bookingReject),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: busy || slotPassed ? null : _accept,
                  child: _loadingAccept
                      ? SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: oc.cardSurface,
                          ),
                        )
                      : Text(l10n.bookingAccept),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Provider: mark in progress bar
// ---------------------------------------------------------------------------

class _MarkInProgressBar extends ConsumerStatefulWidget {
  const _MarkInProgressBar({required this.booking});
  final Booking booking;

  @override
  ConsumerState<_MarkInProgressBar> createState() => _MarkInProgressBarState();
}

class _MarkInProgressBarState extends ConsumerState<_MarkInProgressBar> {
  bool _loading = false;
  Timer? _opensTimer;

  @override
  void initState() {
    super.initState();
    _scheduleOpening();
  }

  @override
  void didUpdateWidget(_MarkInProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.booking.scheduledAt != widget.booking.scheduledAt) {
      _scheduleOpening();
    }
  }

  @override
  void dispose() {
    _opensTimer?.cancel();
    super.dispose();
  }

  /// Enables the button by itself once the start window opens.
  void _scheduleOpening() {
    _opensTimer?.cancel();
    final opens = startOpensAt(widget.booking.scheduledAt);
    if (opens == null) return;
    final wait = opens.difference(DateTime.now());
    if (wait.isNegative || wait > const Duration(days: 1)) return;
    _opensTimer = Timer(wait, () {
      if (mounted) setState(() {});
    });
  }

  Future<void> _markInProgress() async {
    final l10n = AppLocalizations.of(context)!;
    final startedMsg = l10n.bookingServiceStarted;
    final startErrMsg = l10n.bookingStartError;
    final tooEarlyMsg = l10n.bookingStartTooEarly;
    final confirmed = await showConfirmSheet(
      context,
      title: l10n.bookingStartConfirmTitle,
      message: l10n.bookingStartConfirmContent,
      confirmLabel: l10n.bookingStartConfirmButton,
      cancelLabel: l10n.cancel,
    );
    if (!confirmed || !mounted) return;
    setState(() => _loading = true);
    try {
      await ref.read(markInProgressUseCaseProvider).call(widget.booking.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(startedMsg)));
      }
    } on FirebaseFunctionsException catch (e) {
      final details = e.details;
      final tooEarly = details is Map && details['reason'] == 'too_early';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tooEarly ? tooEarlyMsg : (e.message ?? startErrMsg)),
            backgroundColor: context.oc.error,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(startErrMsg),
            backgroundColor: context.oc.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final scheduledAt = widget.booking.scheduledAt;
    final canStart = canStartService(scheduledAt, DateTime.now());
    final locale = Localizations.localeOf(context).toString();
    return GlassFooter(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canStart) ...[
            Text(
              l10n.bookingStartOpensAt(
                DateFormat(
                  'EEE d MMM, HH:mm',
                  locale,
                ).format(toServiceTime(startOpensAt(scheduledAt)!)),
                l10n.serviceTimeZoneHint,
              ),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
            ),
            const SizedBox(height: 8),
          ],
          ElevatedButton(
            onPressed: _loading || !canStart ? null : _markInProgress,
            child: _loading
                ? SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: oc.cardSurface,
                    ),
                  )
                : Text(l10n.bookingStartService),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Client: cancel booking bar (status == requested)
// ---------------------------------------------------------------------------

class _CancelBookingBar extends ConsumerStatefulWidget {
  const _CancelBookingBar({required this.booking});
  final Booking booking;

  @override
  ConsumerState<_CancelBookingBar> createState() => _CancelBookingBarState();
}

class _CancelBookingBarState extends ConsumerState<_CancelBookingBar> {
  bool _loading = false;

  Future<void> _cancel() async {
    final l10n = AppLocalizations.of(context)!;
    final cancelTitle = l10n.bookingCancelTitle;
    final cancelContent = l10n.bookingCancelContent;
    final cancelNo = l10n.bookingCancelNo;
    final cancelYes = l10n.bookingCancelYes;
    final cancelErr = l10n.bookingCancelError;
    final cancelSuccess = l10n.bookingCancelSuccess;

    final confirmed = await showConfirmSheet(
      context,
      title: cancelTitle,
      message: cancelContent,
      confirmLabel: cancelYes,
      cancelLabel: cancelNo,
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _loading = true);
    try {
      await ref.read(cancelBookingUseCaseProvider).call(widget.booking.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(cancelSuccess)));
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(cancelErr), backgroundColor: context.oc.error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return GlassFooter(
      child: OutlinedButton(
        onPressed: _loading ? null : _cancel,
        style: OutlinedButton.styleFrom(
          foregroundColor: oc.error,
          side: BorderSide(color: oc.error),
        ),
        child: _loading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: oc.error,
                ),
              )
            : Text(l10n.bookingCancelButton),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Client: confirm done bar
// ---------------------------------------------------------------------------

class _ConfirmDoneBar extends ConsumerStatefulWidget {
  const _ConfirmDoneBar({required this.booking});
  final Booking booking;

  @override
  ConsumerState<_ConfirmDoneBar> createState() => _ConfirmDoneBarState();
}

class _ConfirmDoneBarState extends ConsumerState<_ConfirmDoneBar> {
  bool _loading = false;

  Future<void> _confirmDone() async {
    final l10n = AppLocalizations.of(context)!;
    final doneTitle = l10n.bookingConfirmDoneTitle;
    final doneContent = l10n.bookingConfirmDoneContent;
    final confirmLabel = l10n.confirm;
    final cancelLabel = l10n.cancel;
    final doneSuccess = l10n.bookingDoneSuccess;
    final doneErr = l10n.bookingDoneError;

    final confirmed = await showConfirmSheet(
      context,
      title: doneTitle,
      message: doneContent,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    );
    if (!confirmed || !mounted) return;

    setState(() => _loading = true);
    try {
      await ref.read(confirmDoneUseCaseProvider).call(widget.booking.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(doneSuccess)));
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message ?? doneErr),
            backgroundColor: context.oc.error,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(doneErr), backgroundColor: context.oc.error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return GlassFooter(
      child: ElevatedButton(
        onPressed: _loading ? null : _confirmDone,
        child: _loading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: oc.cardSurface,
                ),
              )
            : Text(l10n.bookingConfirmDoneButton),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading + error states
// ---------------------------------------------------------------------------

class _DetailLoading extends StatelessWidget {
  const _DetailLoading();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookingDetailTitle)),
      body: const Center(child: CircularProgressIndicator()),
    );
  }
}

class _DetailError extends StatelessWidget {
  const _DetailError({this.onRetry});

  /// Set for a load failure; null when the booking does not exist.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookingDetailTitle)),
      body: onRetry != null
          ? EmptyStateView.error(onRetry: onRetry)
          : EmptyStateView(
              icon: Icons.search_off_rounded,
              message: l10n.bookingNotFound,
              actionLabel: l10n.back,
              actionIcon: Icons.arrow_back_rounded,
              onAction: () => Navigator.of(context).pop(),
            ),
    );
  }
}
