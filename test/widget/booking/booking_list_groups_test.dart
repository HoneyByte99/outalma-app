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
import 'package:outalma_app/src/application/service/service_providers.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/features/booking/booking_list_page.dart';

import '../../helpers/factories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  testWidgets('the active tab keeps requests apart from what is booked', (
    tester,
  ) async {
    final soon = DateTime.now().add(const Duration(days: 2));
    final bookings = [
      makeTestBooking(id: 'r1', scheduledAt: soon),
      makeTestBooking(
        id: 'a1',
        status: BookingStatus.accepted,
        scheduledAt: soon,
      ),
      makeTestBooking(
        id: 'p1',
        status: BookingStatus.inProgress,
        scheduledAt: soon,
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerBookingsProvider.overrideWith((_) => Stream.value(bookings)),
          serviceDetailProvider.overrideWith((_, _) => Stream.value(null)),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('fr'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const fm.Material(child: BookingListPage()),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.scrollUntilVisible(
      find.text('Confirmées · 2'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('En attente de réponse · 1'), findsOneWidget);
    expect(find.text('Confirmées · 2'), findsOneWidget);
  });
}
