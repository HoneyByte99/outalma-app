// Owner feedback 2026-12-07: the format button named the other view, and dots
// made people count bookings. The switch shows the view on screen; a day shows a number.

// table_calendar's ink looks for the framework Material, not material_ui's.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as fm;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/booking/booking_providers.dart';
import 'package:outalma_app/src/application/provider/provider_providers.dart';
import 'package:outalma_app/src/application/service/service_providers.dart';
import 'package:outalma_app/src/domain/booking/service_time.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/models/blocked_slot.dart';
import 'package:outalma_app/src/domain/models/booking.dart';
import 'package:outalma_app/src/features/booking/booking_list_page.dart';
import 'package:outalma_app/src/features/provider/provider_calendar_page.dart';
import 'package:outalma_app/src/features/shared/calendar_day_marker.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../helpers/factories.dart';

final _today = serviceNow();

Booking _bookingToday(String id, {int hour = 10}) => makeTestBooking(
  id: id,
  status: BookingStatus.accepted,
  scheduledAt: serviceInstant(_today.year, _today.month, _today.day, hour),
);

Future<void> _pump(
  WidgetTester tester,
  Widget page,
  List<Override> overrides, {
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        serviceDetailProvider.overrideWith((_, _) => Stream.value(null)),
        ...overrides,
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light(),
        locale: const Locale('fr'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: fm.Material(child: page),
      ),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  group('bookings page calendar', () {
    final bookings = [
      _bookingToday('a', hour: 9),
      _bookingToday('b', hour: 11),
      _bookingToday('c', hour: 15),
    ];
    final overrides = [
      customerBookingsProvider.overrideWith((_) => Stream.value(bookings)),
    ];

    CalendarFormat format(WidgetTester tester) => tester
        .widget<TableCalendar<Booking>>(find.byType(TableCalendar<Booking>))
        .calendarFormat;

    testWidgets('tapping an option shows that view', (tester) async {
      await _pump(tester, const BookingListPage(), overrides);
      expect(format(tester), CalendarFormat.twoWeeks);

      await tester.tap(find.text('Mois'));
      await tester.pumpAndSettle();
      expect(format(tester), CalendarFormat.month);

      // Tapping the view already on screen keeps it.
      await tester.tap(find.text('Mois'));
      await tester.pumpAndSettle();
      expect(format(tester), CalendarFormat.month);

      await tester.tap(find.text('2 semaines'));
      await tester.pumpAndSettle();
      expect(format(tester), CalendarFormat.twoWeeks);
    });

    testWidgets('the option on screen is the selected one', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const BookingListPage(), overrides);
      expect(
        tester.getSemantics(find.text('2 semaines')),
        isSemantics(
          label: '2 semaines',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: false,
        ),
      );
      expect(
        tester.getSemantics(find.text('Mois')),
        isSemantics(
          label: 'Mois',
          isButton: true,
          hasSelectedState: true,
          isSelected: false,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('a day with three bookings shows 3, not dots', (tester) async {
      await _pump(tester, const BookingListPage(), overrides);
      final badge = find.byType(CalendarCountBadge);
      expect(badge, findsOneWidget);
      expect(
        find.descendant(of: badge, matching: find.text('3')),
        findsOneWidget,
      );
    });
  });

  group('provider calendar', () {
    // Tomorrow, unless that leaves the month on screen.
    final blockedDay = DateTime.utc(_today.year, _today.month, _today.day).add(
      Duration(
        days:
            DateTime.utc(_today.year, _today.month, _today.day + 1).month ==
                _today.month
            ? 1
            : -1,
      ),
    );
    final overrides = [
      providerBookingHistoryProvider.overrideWith(
        (_) => Stream.value([
          _bookingToday('a', hour: 9),
          _bookingToday('b', hour: 11),
          _bookingToday('c', hour: 15),
          makeTestBooking(
            id: 'refused',
            status: BookingStatus.rejected,
            scheduledAt: serviceInstant(
              _today.year,
              _today.month,
              _today.day,
              16,
            ),
          ),
        ]),
      ),
      providerBlockedSlotsProvider.overrideWith(
        (_) => Stream.value([
          BlockedSlot(
            id: 's1',
            date: blockedDay.add(const Duration(hours: 12)),
          ),
        ]),
      ),
    ];

    Finder dayMarker(bool Function(CalendarDayMarker m) test) =>
        find.byWidgetPredicate((w) => w is CalendarDayMarker && test(w));

    testWidgets('a day counts its live bookings', (tester) async {
      await _pump(tester, const ProviderCalendarPage(), overrides);
      final booked = dayMarker((m) => m.count > 0);
      expect(booked, findsOneWidget);
      expect(
        find.descendant(of: booked, matching: find.text('3')),
        findsOneWidget,
      );
    });

    testWidgets('a blocked day shows its sign and no count', (tester) async {
      await _pump(tester, const ProviderCalendarPage(), overrides);
      final blocked = dayMarker((m) => m.blocked);
      expect(blocked, findsOneWidget);
      expect(tester.widget<CalendarDayMarker>(blocked).count, 0);
      expect(
        find.descendant(
          of: blocked,
          matching: find.byType(CalendarBlockedMark),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: blocked, matching: find.byType(CalendarCountBadge)),
        findsNothing,
      );
    });

    testWidgets('the provider calendar has the same view switch', (
      tester,
    ) async {
      await _pump(tester, const ProviderCalendarPage(), overrides);
      CalendarFormat format() => tester
          .widget<TableCalendar<Object>>(find.byType(TableCalendar<Object>))
          .calendarFormat;
      expect(format(), CalendarFormat.month);
      await tester.tap(find.text('2 semaines'));
      await tester.pumpAndSettle();
      expect(format(), CalendarFormat.twoWeeks);
    });
  });

  group('count badge', () {
    Future<void> pumpBadge(WidgetTester tester, int count, ThemeData theme) =>
        tester.pumpWidget(
          MaterialApp(
            theme: theme,
            locale: const Locale('fr'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Center(child: CalendarCountBadge(count: count)),
          ),
        );

    testWidgets('caps at 9+', (tester) async {
      await pumpBadge(tester, 12, AppTheme.light());
      expect(find.text('9+'), findsOneWidget);
    });

    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final (name, theme) in [
      ('light', AppTheme.light),
      ('dark', AppTheme.dark),
    ]) {
      testWidgets('$name: the number reads on its pill', (tester) async {
        await pumpBadge(tester, 2, theme());
        final ctx = tester.element(find.byType(CalendarCountBadge));
        final pill = tester.widget<Container>(
          find.descendant(
            of: find.byType(CalendarCountBadge),
            matching: find.byType(Container),
          ),
        );
        final fill = (pill.decoration! as BoxDecoration).color!;
        final text = tester.widget<Text>(find.text('2')).style!.color!;
        final ground = Color.alphaBlend(fill, ctx.oc.background);
        expect(contrast(text, ground), greaterThanOrEqualTo(4.5));
        expect((pill.decoration! as BoxDecoration).border, isNull);
      });
    }
  });
}
