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
import 'package:outalma_app/src/features/booking/booking_detail_page.dart';
import 'package:outalma_app/src/features/shared/glass_footer.dart';

import '../../helpers/factories.dart';

class _MockStart extends Mock implements MarkInProgressUseCase {}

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

Widget _page(MarkInProgressUseCase start) {
  final booking = makeTestBooking(
    status: BookingStatus.accepted,
    scheduledAt: DateTime.now().subtract(const Duration(minutes: 10)),
  );
  return ProviderScope(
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
      markInProgressUseCaseProvider.overrideWithValue(start),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('fr'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: BookingDetailPage(bookingId: booking.id),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late _MockStart start;

  setUp(() {
    start = _MockStart();
    when(() => start.call(any())).thenAnswer((_) async {});
  });

  testWidgets('Démarrer asks first and starts nothing when dismissed', (
    tester,
  ) async {
    await tester.pumpWidget(_page(start));
    await _settle(tester);

    // The action sits in the glass footer, like every booking action.
    expect(
      find.ancestor(
        of: find.text('Démarrer le service'),
        matching: find.byType(GlassFooter),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Démarrer le service'));
    await _settle(tester);
    expect(find.text('Démarrer le service ?'), findsOneWidget);

    await tester.tap(find.text('Annuler'));
    await _settle(tester);
    verifyNever(() => start.call(any()));
  });

  testWidgets('Démarrer starts the service once confirmed', (tester) async {
    await tester.pumpWidget(_page(start));
    await _settle(tester);

    await tester.tap(find.text('Démarrer le service'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Démarrer'));
    await _settle(tester);
    verify(() => start.call('booking-001')).called(1);
  });
}
