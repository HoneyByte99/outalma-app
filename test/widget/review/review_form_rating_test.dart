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
import 'package:outalma_app/src/application/booking/booking_providers.dart';
import 'package:outalma_app/src/application/review/review_providers.dart';
import 'package:outalma_app/src/application/service/service_providers.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/enums/reviewer_role.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/features/review/review_form_page.dart';

import '../../helpers/factories.dart';

class _MockCreateReview extends Mock implements CreateReviewUseCase {}

class _ClientAuth extends AuthNotifier {
  @override
  Future<AuthState> build() async => AuthAuthenticated(
    AppUser(
      id: 'customer-001',
      displayName: 'Client',
      email: 'c@test.com',
      country: 'SN',
      activeMode: ActiveMode.client,
      createdAt: DateTime(2024, 1, 1),
    ),
  );
}

Future<void> _pumpForm(WidgetTester tester, CreateReviewUseCase create) async {
  final booking = makeTestBooking(status: BookingStatus.done);
  final container = ProviderContainer(
    overrides: [
      authNotifierProvider.overrideWith(() => _ClientAuth()),
      bookingDetailProvider(
        booking.id,
      ).overrideWith((_) => Stream.value(booking)),
      serviceDetailProvider(
        booking.serviceId,
      ).overrideWith((_) => Stream.value(null)),
      createReviewUseCaseProvider.overrideWithValue(create),
    ],
  );
  addTearDown(container.dispose);
  // The page reads the session once, when the booking arrives.
  await container.read(authNotifierProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('fr'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ReviewFormPage(bookingId: booking.id),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

ElevatedButton _submit(WidgetTester tester) => tester.widget<ElevatedButton>(
  find.widgetWithText(ElevatedButton, "Envoyer l'avis"),
);

void main() {
  late _MockCreateReview create;

  setUpAll(() => registerFallbackValue(ReviewerRole.client));

  setUp(() {
    create = _MockCreateReview();
    when(
      () => create.call(
        bookingId: any(named: 'bookingId'),
        reviewerId: any(named: 'reviewerId'),
        revieweeId: any(named: 'revieweeId'),
        reviewerRole: any(named: 'reviewerRole'),
        rating: any(named: 'rating'),
        comment: any(named: 'comment'),
        categoryId: any(named: 'categoryId'),
      ),
    ).thenAnswer((_) async {});
  });

  testWidgets('no star is preselected and the form cannot be sent yet', (
    tester,
  ) async {
    await _pumpForm(tester, create);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.byIcon(Icons.star_outline_rounded), findsNWidgets(5));
    expect(find.text('Touchez une étoile pour noter.'), findsOneWidget);
    expect(_submit(tester).onPressed, isNull);
  });

  testWidgets('the picked score is the one sent', (tester) async {
    await _pumpForm(tester, create);
    await tester.tap(find.byIcon(Icons.star_outline_rounded).at(3));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(4));
    expect(find.text('Touchez une étoile pour noter.'), findsNothing);

    await tester.tap(find.widgetWithText(ElevatedButton, "Envoyer l'avis"));
    await tester.pumpAndSettle();
    verify(
      () => create.call(
        bookingId: any(named: 'bookingId'),
        reviewerId: 'customer-001',
        revieweeId: 'provider-001',
        reviewerRole: ReviewerRole.client,
        rating: 4,
        comment: any(named: 'comment'),
        categoryId: any(named: 'categoryId'),
      ),
    ).called(1);
  });
}
