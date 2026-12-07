import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../shared/service_title.dart';
import '../shared/booking_status_pill.dart';
import '../shared/app_calendar_style.dart';
import '../shared/calendar_day_marker.dart';
import '../shared/calendar_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../app/app_shell.dart';
import '../../app/app_spacing.dart';
import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../shared/mode_badge.dart';
import '../shared/soft_top_edge.dart';
import '../shared/large_title_app_bar.dart';
import '../shared/scroll_fold.dart';
import '../shared/schedule_label.dart';
import '../../application/booking/booking_providers.dart';
import '../../application/provider/provider_providers.dart';
import '../../application/service/service_providers.dart';
import '../../application/user/user_providers.dart';
import '../../domain/enums/active_mode.dart';
import '../../core/utils/date_utils.dart' as date_utils;
import '../../domain/booking/service_time.dart';
import '../../domain/enums/booking_status.dart';
import '../../domain/models/booking.dart';

class BookingListPage extends ConsumerStatefulWidget {
  const BookingListPage({super.key});

  @override
  ConsumerState<BookingListPage> createState() => _BookingListPageState();
}

class _BookingListPageState extends ConsumerState<BookingListPage>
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
    final tabBar = TabBar(
      controller: _tabController,
      tabs: [
        Tab(text: l10n.tabActive),
        Tab(text: l10n.tabDone),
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
              title: l10n.bookingsTitle,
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
            child: TabBarView(
              controller: _tabController,
              children: const [
                _BookingTab(isActive: true),
                _BookingTab(isActive: false),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab content
// ---------------------------------------------------------------------------

class _BookingTab extends ConsumerWidget {
  const _BookingTab({required this.isActive});

  final bool isActive;

  static const _activeStatuses = {
    BookingStatus.requested,
    BookingStatus.accepted,
    BookingStatus.inProgress,
  };

  static const _doneStatuses = {
    BookingStatus.done,
    BookingStatus.rejected,
    BookingStatus.cancelled,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isProvider = ref.watch(activeModeProvider) == ActiveMode.provider;
    final bookingsAsync = isProvider
        ? ref.watch(providerBookingHistoryProvider)
        : ref.watch(customerBookingsProvider);

    return bookingsAsync.when(
      loading: () => const _BookingListLoading(),
      error: (_, __) => _BookingListError(
        onRetry: () => isProvider
            ? ref.invalidate(providerBookingHistoryProvider)
            : ref.invalidate(customerBookingsProvider),
      ),
      data: (bookings) {
        final filtered = bookings.where((b) {
          return isActive
              ? _activeStatuses.contains(b.status)
              : _doneStatuses.contains(b.status);
        }).toList();

        if (filtered.isEmpty) {
          return _BookingListEmpty(isActive: isActive);
        }

        // Active tab: calendar + list. Done tab: simple list.
        if (isActive) {
          return _ActiveBookingsWithCalendar(bookings: filtered);
        }

        filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: filtered.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) => _BookingCard(booking: filtered[i]),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Active bookings with mini calendar
// ---------------------------------------------------------------------------

class _ActiveBookingsWithCalendar extends StatefulWidget {
  const _ActiveBookingsWithCalendar({required this.bookings});
  final List<Booking> bookings;

  @override
  State<_ActiveBookingsWithCalendar> createState() =>
      _ActiveBookingsWithCalendarState();
}

class _ActiveBookingsWithCalendarState
    extends State<_ActiveBookingsWithCalendar> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  CalendarFormat _format = CalendarFormat.twoWeeks;
  PageController? _pages;

  // Appointment days are those of the service location, as in the provider calendar.
  List<Booking> _bookingsOn(DateTime day) => widget.bookings
      .where(
        (b) => b.scheduledAt != null && isOnServiceDay(b.scheduledAt!, day),
      )
      .toList();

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

    // Filter by selected day if any
    var displayed = widget.bookings;
    if (_selectedDay != null) {
      displayed = _bookingsOn(_selectedDay!);
    }
    // Sort by scheduledAt (upcoming first), fallback to createdAt
    displayed.sort((a, b) {
      final aDate = a.scheduledAt ?? a.createdAt;
      final bDate = b.scheduledAt ?? b.createdAt;
      return aDate.compareTo(bDate);
    });
    final pending = displayed
        .where((b) => b.status == BookingStatus.requested)
        .toList();
    final confirmed = displayed
        .where((b) => b.status != BookingStatus.requested)
        .toList();

    return CustomScrollView(
      slivers: [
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
          child: TableCalendar<Booking>(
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
                // Tap same day again → deselect
                if (isSameDay(_selectedDay, selected)) {
                  _selectedDay = null;
                } else {
                  _selectedDay = selected;
                }
                _focusedDay = focused;
              });
            },
            onPageChanged: (focused) => setState(() => _focusedDay = focused),
            eventLoader: _bookingsOn,
            calendarStyle: appCalendarStyle(context, format: _format),
            daysOfWeekStyle: appDaysOfWeekStyle(context),
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, day, events) => events.isEmpty
                  ? null
                  : CalendarDayMarker(
                      count: events.length,
                      muted:
                          _format == CalendarFormat.month &&
                          day.month != _focusedDay.month,
                    ),
            ),
          ),
        ),

        // Selected day chip
        if (_selectedDay != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  // The whole chip clears the date filter, a large tap target
                  // without inflating the compact pill height.
                  GestureDetector(
                    onTap: () => setState(() => _selectedDay = null),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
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
                          Container(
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
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Booking list
        if (displayed.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  _selectedDay != null
                      ? l10n.bookingNoDateToday
                      : l10n.bookingNoUpcoming,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: oc.secondaryText),
                ),
              ),
            ),
          )
        else ...[
          // Requests still waiting for an answer, apart from what is booked.
          for (final (title, group) in [
            (l10n.bookingSectionPending, pending),
            (l10n.bookingSectionConfirmed, confirmed),
          ])
            if (group.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: Text(
                    '$title · ${group.length}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: oc.secondaryText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverList.separated(
                  itemCount: group.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _BookingCard(booking: group[i]),
                ),
              ),
            ],
          SliverToBoxAdapter(
            child: SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Booking card
// ---------------------------------------------------------------------------

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final serviceAsync = ref.watch(serviceDetailProvider(booking.serviceId));

    final serviceTitle = serviceAsync.titleOr(AppLocalizations.of(context)!);
    final dateLabel = date_utils.formatAbsoluteDate(
      booking.createdAt,
      l10n.localeName,
    );

    // Card hierarchy A.4:
    //   Dominant   = service title + status chip
    //   Secondary  = scheduled date (with icon accent)
    //   Tertiary   = request message (truncated metadata)
    return GestureDetector(
      onTap: () => context.push(AppRoutes.bookingDetail(booking.id)),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.l),
        decoration: BoxDecoration(
          color: oc.cardSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
          border: Border.all(color: oc.border),
          boxShadow: [
            BoxShadow(
              color: oc.shadow,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    serviceTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                BookingStatusPill.of(booking),
              ],
            ),
            if (booking.scheduledAt != null) ...[
              const SizedBox(height: AppSpacing.s),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: oc.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    l10n.bookingScheduledAt(
                      formatScheduleShort(
                        booking.scheduledAt!,
                        l10n.localeName,
                      ),
                    ),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: oc.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.bookingRequestedAt(dateLabel),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
            ),
            if (booking.requestMessage.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s),
              Text(
                booking.requestMessage,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading state
// ---------------------------------------------------------------------------

class _BookingListLoading extends StatelessWidget {
  const _BookingListLoading();

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        height: 90,
        decoration: BoxDecoration(
          color: oc.border,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty + error states
// ---------------------------------------------------------------------------

class _BookingListEmpty extends StatelessWidget {
  const _BookingListEmpty({required this.isActive});

  final bool isActive;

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
            Icon(
              isActive ? Icons.calendar_today_outlined : Icons.history_outlined,
              size: 56,
              color: oc.icons,
            ),
            const SizedBox(height: 16),
            Text(
              isActive ? l10n.bookingsActiveEmpty : l10n.bookingsDoneEmpty,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: oc.secondaryText),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingListError extends StatelessWidget {
  const _BookingListError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off_outlined, size: 56, color: oc.icons),
          const SizedBox(height: 16),
          Text(
            l10n.errorLoading,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
