import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/application/booking/booking_actions.dart';
import 'package:outalma_app/src/application/booking/booking_providers.dart';
import 'package:outalma_app/src/application/phone_share/phone_share_providers.dart';
import 'package:outalma_app/src/application/review/review_providers.dart';
import 'package:outalma_app/src/application/service/service_providers.dart';
import 'package:outalma_app/src/application/user/public_profile_providers.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/domain/models/booking.dart';
import 'package:outalma_app/src/features/booking/booking_detail_page.dart';

import '../../helpers/factories.dart';

class _MockReject extends Mock implements RejectBookingUseCase {}

class _ProviderAuth extends AuthNotifier {
  @override
  Future<AuthState> build() async => AuthAuthenticated(
    AppUser(
      id: 'provider-001',
      displayName: 'Prestataire',
      email: 'p@test.com',
      country: 'SN',
      activeMode: ActiveMode.provider,
      createdAt: DateTime(2024, 1, 1),
    ),
  );
}

Widget _page(Booking booking, RejectBookingUseCase reject) => ProviderScope(
  overrides: [
    authNotifierProvider.overrideWith(() => _ProviderAuth()),
    firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
    bookingDetailProvider(
      booking.id,
    ).overrideWith((_) => Stream.value(booking)),
    serviceDetailProvider(
      booking.serviceId,
    ).overrideWith((_) => Stream.value(null)),
    publicProfileByIdProvider.overrideWith((_, _) => Stream.value(null)),
    phoneShareProvider.overrideWith((_, _) => Stream.value(null)),
    myReviewForBookingProvider(
      booking.id,
    ).overrideWith((_) => Stream.value(null)),
    rejectBookingUseCaseProvider.overrideWithValue(reject),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('fr'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: BookingDetailPage(bookingId: booking.id),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late _MockReject reject;

  setUp(() {
    reject = _MockReject();
    when(
      () => reject.call(any(), reason: any(named: 'reason')),
    ).thenAnswer((_) async {});
  });

  final upcoming = makeTestBooking(
    scheduledAt: DateTime.now().add(const Duration(days: 1)),
  );

  testWidgets('Refuser asks first and refuses nothing when backed out', (
    tester,
  ) async {
    await tester.pumpWidget(_page(upcoming, reject));
    await _settle(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Refuser'));
    await _settle(tester);
    expect(find.text('Refuser la demande ?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-sheet-cancel')));
    await _settle(tester);
    verifyNever(() => reject.call(any(), reason: any(named: 'reason')));
  });

  testWidgets('the reason typed goes with the refusal', (tester) async {
    await tester.pumpWidget(_page(upcoming, reject));
    await _settle(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Refuser'));
    await _settle(tester);
    await tester.enterText(
      find.byKey(const Key('confirm-sheet-field')),
      'Indisponible ce jour-là',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('booking-reject-confirm')));
    await _settle(tester);
    verify(
      () => reject.call('booking-001', reason: 'Indisponible ce jour-là'),
    ).called(1);
  });

  testWidgets('past its slot a request cannot be accepted', (tester) async {
    final past = makeTestBooking(
      scheduledAt: DateTime.now().subtract(const Duration(hours: 1)),
    );
    await tester.pumpWidget(_page(past, reject));
    await _settle(tester);
    expect(find.byKey(const Key('booking-slot-passed')), findsOneWidget);
    expect(
      find.text(
        'Le créneau est passé : vous pouvez seulement refuser, la demande va expirer.',
      ),
      findsOneWidget,
      reason: 'the header must not still ask to answer before the slot',
    );
    final accept = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Accepter'),
    );
    expect(accept.onPressed, isNull);
  });

  testWidgets('an auto-closed booking says so in the timeline', (tester) async {
    final closed = makeTestBooking(
      status: BookingStatus.done,
      startedAt: DateTime.now().subtract(const Duration(days: 3)),
      doneAt: DateTime.now().subtract(const Duration(days: 1)),
    ).copyWith(autoClosed: true);
    await tester.pumpWidget(_page(closed, reject));
    await _settle(tester);
    await tester.scrollUntilVisible(
      find.text('Clôturée automatiquement'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Clôturée automatiquement'), findsOneWidget);
  });

  testWidgets('an expired request says so at the top', (tester) async {
    final expired = makeTestBooking(
      status: BookingStatus.cancelled,
      cancelledAt: DateTime.now(),
    ).copyWith(cancelledBy: 'system', cancelReason: 'expired');
    await tester.pumpWidget(_page(expired, reject));
    await _settle(tester);
    expect(
      find.text('Le créneau est passé sans réponse : la demande est annulée.'),
      findsOneWidget,
    );
    expect(find.text('Expirée sans réponse'), findsWidgets);
  });

  testWidgets('the header says where the request stands for the provider', (
    tester,
  ) async {
    await tester.pumpWidget(_page(upcoming, reject));
    await _settle(tester);
    expect(find.byKey(const Key('booking-status-header')), findsOneWidget);
    expect(
      find.text('Répondez avant le créneau, sinon la demande expire.'),
      findsOneWidget,
    );
  });

  testWidgets('the provider gets the way to an accepted booking', (
    tester,
  ) async {
    final accepted =
        makeTestBooking(
          status: BookingStatus.accepted,
          scheduledAt: DateTime.now().add(const Duration(days: 1)),
        ).copyWith(
          addressSnapshot: {
            'address': 'Mermoz, Dakar',
            'lat': 14.7,
            'lng': -17.47,
          },
        );
    await tester.pumpWidget(_page(accepted, reject));
    await _settle(tester);
    await tester.scrollUntilVisible(
      find.text('Mermoz, Dakar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byIcon(Icons.directions_outlined), findsOneWidget);
  });
}
