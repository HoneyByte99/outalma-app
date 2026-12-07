import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../shared/service_title.dart';
import '../shared/app_calendar_style.dart';
import '../shared/calendar_day_marker.dart';
import '../shared/calendar_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../app/app_spacing.dart';
import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../application/provider/provider_providers.dart';
import '../../domain/booking/service_time.dart';
import '../../domain/enums/booking_status.dart';
import '../shared/booking_status_label.dart';
import '../../application/service/service_providers.dart';
import '../../domain/models/blocked_slot.dart';
import '../../domain/models/booking.dart';
import '../shared/app_sheet.dart';
import '../shared/confirm_sheet.dart';

class ProviderCalendarPage extends ConsumerStatefulWidget {
  const ProviderCalendarPage({super.key});

  @override
  ConsumerState<ProviderCalendarPage> createState() =>
      _ProviderCalendarPageState();
}

class _ProviderCalendarPageState extends ConsumerState<ProviderCalendarPage> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  CalendarFormat _format = CalendarFormat.month;
  PageController? _pages;

  void _turnPage(bool forward) {
    const duration = Duration(milliseconds: 300);
    if (forward) {
      _pages?.nextPage(duration: duration, curve: Curves.easeOut);
    } else {
      _pages?.previousPage(duration: duration, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final oc = context.oc;
    final bookingsAsync = ref.watch(providerBookingHistoryProvider);
    final blockedAsync = ref.watch(providerBlockedSlotsProvider);
    final bookings = bookingsAsync.valueOrNull ?? [];
    final blockedSlots = blockedAsync.valueOrNull ?? [];
    // Surface load failures: a silently-empty calendar could make the provider
    // think a taken slot is free.
    final hasError = bookingsAsync.hasError || blockedAsync.hasError;

    return Scaffold(
      backgroundColor: oc.background,
      appBar: AppBar(
        title: Text(l10n.inboxCalendarTooltip),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showBlockSlotSheet(context),
        backgroundColor: oc.primary,
        foregroundColor: context.oc.onFill,
        icon: const Icon(Icons.block_outlined, size: 20),
        label: Text(l10n.calendarBlockAction),
      ),
      body: CustomScrollView(
        slivers: [
          if (hasError)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: oc.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
                  border: Border.all(color: oc.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.wifi_off_rounded, size: 18, color: oc.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.errorGeneral,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: oc.error),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        ref.invalidate(providerBookingHistoryProvider);
                        ref.invalidate(providerBlockedSlotsProvider);
                      },
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: AppCalendarHeader(
              focusedDay: _focusedDay,
              format: _format,
              onFormatChanged: (format) => setState(() => _format = format),
              onPrevious: () => _turnPage(false),
              onNext: () => _turnPage(true),
            ),
          ),
          SliverToBoxAdapter(
            child: TableCalendar<Object>(
              locale: locale,
              startingDayOfWeek: StartingDayOfWeek.monday,
              headerVisible: false,
              calendarFormat: _format,
              onFormatChanged: (format) => setState(() => _format = format),
              availableCalendarFormats: {
                CalendarFormat.twoWeeks: l10n.calendarFormatTwoWeeks,
                CalendarFormat.month: l10n.calendarFormatMonth,
              },
              // A vertical drag scrolls the page; the view changes only through its switch.
              availableGestures: AvailableGestures.horizontalSwipe,
              onCalendarCreated: (controller) => _pages = controller,
              rowHeight: appCalendarRowHeight,
              firstDay: DateTime.now().subtract(const Duration(days: 365)),
              lastDay: DateTime.now().add(const Duration(days: 365)),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              onDaySelected: (selected, focused) {
                setState(() {
                  _selectedDay = selected;
                  _focusedDay = focused;
                });
              },
              onPageChanged: (focused) => setState(() => _focusedDay = focused),
              eventLoader: (day) => _eventsForDay(day, bookings, blockedSlots),
              calendarStyle: appCalendarStyle(context, format: _format),
              daysOfWeekStyle: appDaysOfWeekStyle(context),
              calendarBuilders: CalendarBuilders(
                // A blocked day carries its own sign, never a number.
                markerBuilder: (context, day, events) => events.isEmpty
                    ? null
                    : CalendarDayMarker(
                        count: events.whereType<Booking>().length,
                        blocked: events.any((e) => e is BlockedSlot),
                        muted:
                            _format == CalendarFormat.month &&
                            day.month != _focusedDay.month,
                      ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: Divider(height: 1)),

          // Legend
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  _LegendItem(
                    mark: const CalendarCountBadge(count: 1),
                    label: l10n.calendarLegendBooking,
                  ),
                  const SizedBox(width: 20),
                  _LegendItem(
                    mark: const CalendarBlockedMark(),
                    label: l10n.calendarLegendBlocked,
                  ),
                ],
              ),
            ),
          ),

          // Day selection chip: tap X to clear and show all upcoming
          if (_selectedDay != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: oc.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 14,
                            color: oc.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            DateFormat(
                              'EEE d MMM',
                              locale,
                            ).format(_selectedDay!),
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: oc.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => setState(() => _selectedDay = null),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: oc.primary.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close,
                                size: 12,
                                color: oc.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Day detail OR upcoming bookings: not both
          if (_selectedDay != null)
            _DayDetailSliver(
              day: _selectedDay!,
              bookings: bookings,
              blockedSlots: blockedSlots,
            )
          else
            _UpcomingBookingsSliver(bookings: bookings),
        ],
      ),
    );
  }

  List<Object> _eventsForDay(
    DateTime day,
    List<Booking> bookings,
    List<BlockedSlot> slots,
  ) {
    final events = <Object>[];
    for (final b in bookings) {
      if (b.scheduledAt != null &&
          isOnServiceDay(b.scheduledAt!, day) &&
          b.status.isActive) {
        events.add(b);
      }
    }
    for (final s in slots) {
      if (s.coversDay(day)) events.add(s);
    }
    return events;
  }

  Future<void> _showBlockSlotSheet(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final errorColor = context.oc.error;
    final blockedMsg = AppLocalizations.of(context)!.calendarBlockSaved;
    final errorMsg = AppLocalizations.of(context)!.bookingStartError;
    final result = await showAppSheet<BlockedSlot>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BlockSlotSheet(initialDate: _selectedDay),
    );
    if (result != null && mounted) {
      final authState = ref.read(authNotifierProvider).valueOrNull;
      if (authState is AuthAuthenticated) {
        try {
          await ref
              .read(providerRepositoryProvider)
              .addBlockedSlot(authState.user.id, result);
          ref.invalidate(providerBlockedSlotsProvider);
          // Select the blocked day to show it in the detail section
          if (mounted) {
            setState(() => _selectedDay = result.date);
          }
          messenger.showSnackBar(SnackBar(content: Text(blockedMsg)));
        } catch (_) {
          messenger.showSnackBar(
            SnackBar(content: Text(errorMsg), backgroundColor: errorColor),
          );
        }
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Day detail: shows bookings + blocked slots for selected day
// ---------------------------------------------------------------------------

class _DayDetailSliver extends ConsumerWidget {
  const _DayDetailSliver({
    required this.day,
    required this.bookings,
    required this.blockedSlots,
  });

  final DateTime day;
  final List<Booking> bookings;
  final List<BlockedSlot> blockedSlots;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final oc = context.oc;
    final dayBookings = bookings.where((b) {
      return b.scheduledAt != null &&
          isOnServiceDay(b.scheduledAt!, day) &&
          b.status.isActive;
    }).toList()..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));

    final daySlots = blockedSlots.where((s) => s.coversDay(day)).toList();

    if (dayBookings.isEmpty && daySlots.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Row(
            children: [
              Icon(Icons.event_available_outlined, size: 20, color: oc.icons),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context)!.bookingNoDateToday,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: oc.secondaryText),
              ),
            ],
          ),
        ),
      );
    }

    final items = <Widget>[
      for (final b in dayBookings) _BookingTile(booking: b),
      for (final s in daySlots)
        _BlockedSlotTile(
          slot: s,
          onDelete: () async {
            final authState = ref.read(authNotifierProvider).valueOrNull;
            if (authState is! AuthAuthenticated) return;
            final l10n = AppLocalizations.of(context)!;
            final confirmed = await showConfirmSheet(
              context,
              title: l10n.calendarDeleteSlotTitle,
              message: l10n.calendarDeleteSlotBody,
              confirmLabel: l10n.calendarDeleteSlotConfirm,
              cancelLabel: l10n.bookingBack,
              destructive: true,
            );
            if (confirmed) {
              await ref
                  .read(providerRepositoryProvider)
                  .removeBlockedSlot(authState.user.id, s.id);
            }
          },
        ),
    ];

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => items[i],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Upcoming bookings: shown when no day is selected
// ---------------------------------------------------------------------------

class _UpcomingBookingsSliver extends StatelessWidget {
  const _UpcomingBookingsSliver({required this.bookings});
  final List<Booking> bookings;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final now = DateTime.now();
    final upcoming =
        bookings
            .where(
              (b) =>
                  b.scheduledAt != null &&
                  b.scheduledAt!.isAfter(now) &&
                  (b.status == BookingStatus.accepted ||
                      b.status == BookingStatus.inProgress ||
                      b.status == BookingStatus.requested),
            )
            .toList()
          ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));

    if (upcoming.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.event_available_outlined, size: 48, color: oc.icons),
              const SizedBox(height: 12),
              Text(
                AppLocalizations.of(context)!.bookingNoUpcoming,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: oc.secondaryText),
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      sliver: SliverList.builder(
        itemCount: upcoming.length + 1, // +1 for header
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                AppLocalizations.of(context)!.timelineUpcoming,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            );
          }
          return _UpcomingBookingTile(booking: upcoming[i - 1]);
        },
      ),
    );
  }
}

class _UpcomingBookingTile extends ConsumerWidget {
  const _UpcomingBookingTile({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final serviceTitle = ref
        .watch(serviceDetailProvider(booking.serviceId))
        .titleOr(l10n);
    final dateFmt = DateFormat('EEE d MMM', locale);
    final timeFmt = DateFormat('HH:mm', locale);
    final slot = toServiceTime(booking.scheduledAt!);
    final dateStr = dateFmt.format(slot);
    final timeStr = timeFmt.format(slot);

    return GestureDetector(
      onTap: () => context.push(AppRoutes.bookingDeepLink(booking.id)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: oc.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: oc.border),
        ),
        child: Row(
          children: [
            // Date column
            Container(
              width: 50,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: oc.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Text(
                    dateStr.split(' ').first.toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: oc.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    slot.day.toString(),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: oc.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    serviceTitle,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '\u00e0 $timeStr',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: oc.icons),
          ],
        ),
      ),
    );
  }
}

class _BookingTile extends ConsumerWidget {
  const _BookingTile({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final serviceTitle = ref
        .watch(serviceDetailProvider(booking.serviceId))
        .titleOr(l10n);
    final timeFmt = DateFormat('HH:mm', locale);
    final timeStr = booking.scheduledAt != null
        ? timeFmt.format(toServiceTime(booking.scheduledAt!))
        : '-';

    return GestureDetector(
      onTap: () => context.push(AppRoutes.bookingDeepLink(booking.id)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: oc.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: oc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: oc.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    serviceTitle,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '$timeStr - ${booking.statusLabelOf(l10n)}',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: oc.icons),
          ],
        ),
      ),
    );
  }
}

class _BlockedSlotTile extends StatelessWidget {
  const _BlockedSlotTile({required this.slot, required this.onDelete});
  final BlockedSlot slot;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final timeFmt = DateFormat('HH:mm', locale);
    final dayFmt = DateFormat('d MMM', locale);
    final label = slot.isFullDay
        ? l10n.calendarFullDay
        : slot.isMultiDay
        ? '${dayFmt.format(slot.firstDay)} \u2192 ${dayFmt.format(slot.lastDay)}'
        : '${timeFmt.format(slot.date.toUtc())} - '
              '${timeFmt.format(slot.endDate!.toUtc())}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: oc.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: oc.error.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(
              color: oc.error,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                ),
                if (slot.reason != null && slot.reason!.isNotEmpty)
                  Text(
                    slot.reason!,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                  ),
              ],
            ),
          ),
          GestureDetector(
            onTap: onDelete,
            child: Icon(Icons.delete_outline, size: 20, color: oc.error),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Block slot bottom sheet
// ---------------------------------------------------------------------------

class _BlockSlotSheet extends StatefulWidget {
  const _BlockSlotSheet({this.initialDate});
  final DateTime? initialDate;

  @override
  State<_BlockSlotSheet> createState() => _BlockSlotSheetState();
}

class _BlockSlotSheetState extends State<_BlockSlotSheet> {
  late DateTime _startDate;
  int _durationDays = 1; // 1 = single day, >1 = multi-day

  // Up to a month, so holidays of several weeks fit in one block.
  static const _blockDurations = [1, 2, 3, 7, 14, 21, 30];
  bool _fullDay = true;
  int _startHour = 8;
  int _endHour = 18;
  final _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _startDate =
        widget.initialDate ?? DateTime.now().add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _addDay() =>
      setState(() => _startDate = _startDate.add(const Duration(days: 1)));

  void _subtractDay() {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    if (_startDate.isAfter(tomorrow)) {
      setState(() => _startDate = _startDate.subtract(const Duration(days: 1)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final oc = context.oc;
    final dateFmt = DateFormat('EEE d MMM', locale);
    final endDate = _startDate.add(Duration(days: _durationDays - 1));

    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: oc.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.calendarBlockTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),

            // Date navigation: no showDatePicker (crashes on web)
            Text(
              l10n.bookingStep2PickDate,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: oc.inputFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: oc.border),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _subtractDay,
                    icon: Icon(Icons.chevron_left, color: oc.primary),
                  ),
                  Expanded(
                    child: Text(
                      dateFmt.format(_startDate),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _addDay,
                    icon: Icon(Icons.chevron_right, color: oc.primary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Duration
            Text(
              l10n.calendarBlockDuration,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _blockDurations.map((d) {
                final active = _durationDays == d;
                final label = l10n.calendarBlockDays(d);
                return ChoiceChip(
                  label: Text(label),
                  selected: active,
                  selectedColor: oc.primary.withValues(alpha: 0.12),
                  labelStyle: TextStyle(
                    color: active ? oc.primary : oc.primaryText,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                  onSelected: (_) => setState(() => _durationDays = d),
                );
              }).toList(),
            ),
            if (_durationDays > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${dateFmt.format(_startDate)} \u2192 ${dateFmt.format(endDate)}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                ),
              ),
            const SizedBox(height: 16),

            // Full day toggle (only for single day)
            if (_durationDays == 1) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.calendarFullDay,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  Switch(
                    value: _fullDay,
                    onChanged: (v) => setState(() => _fullDay = v),
                    activeThumbColor: oc.primary,
                  ),
                ],
              ),
              if (!_fullDay) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _HourSelector(
                        label: l10n.bookingStep2PickTime,
                        value: _startHour,
                        onChanged: (h) => setState(() => _startHour = h),
                        oc: oc,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '-',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Expanded(
                      child: _HourSelector(
                        label: l10n.bookingStep2PickTime,
                        value: _endHour,
                        onChanged: (h) => setState(() => _endHour = h),
                        oc: oc,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
            ],

            // Reason
            TextField(
              controller: _reasonController,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(hintText: l10n.calendarBlockReason),
            ),
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _save,
                child: Text(l10n.zoneValidate),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _save() {
    final reason = _reasonController.text.trim().isEmpty
        ? null
        : _reasonController.text.trim();

    DateTime startDt;
    DateTime? endDt;

    // Use UTC noon to avoid timezone day-shift (local midnight → UTC = previous day)
    if (_durationDays > 1) {
      startDt = DateTime.utc(
        _startDate.year,
        _startDate.month,
        _startDate.day,
        12,
      );
      final ed = _startDate.add(Duration(days: _durationDays - 1));
      endDt = DateTime.utc(ed.year, ed.month, ed.day, 23, 59);
    } else if (_fullDay) {
      startDt = DateTime.utc(
        _startDate.year,
        _startDate.month,
        _startDate.day,
        12,
      );
    } else {
      startDt = DateTime.utc(
        _startDate.year,
        _startDate.month,
        _startDate.day,
        _startHour,
      );
      endDt = DateTime.utc(
        _startDate.year,
        _startDate.month,
        _startDate.day,
        _endHour,
      );
    }

    Navigator.of(
      context,
    ).pop(BlockedSlot(id: '', date: startDt, endDate: endDt, reason: reason));
  }
}

/// Simple hour selector: no showTimePicker overlay (crashes on web).
class _HourSelector extends StatelessWidget {
  const _HourSelector({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.oc,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final OutalmaColors oc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: oc.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: oc.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: value,
          isExpanded: true,
          isDense: true,
          items: List.generate(
            24,
            (i) => DropdownMenuItem(
              value: i,
              child: Text('${i.toString().padLeft(2, '0')}h00'),
            ),
          ),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.mark, required this.label});
  final Widget mark;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: mark),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
