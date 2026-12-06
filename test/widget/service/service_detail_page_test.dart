// Harness widget tests for ServiceDetailPage.
// Overrides serviceDetailProvider to emit a fake Service; overrides
// authNotifierProvider so the page does not crash on Firebase init.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/application/review/review_providers.dart';
import 'package:outalma_app/src/application/service/service_providers.dart';
import 'package:outalma_app/src/application/user/public_profile_providers.dart';
import 'package:outalma_app/src/application/user/user_providers.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/enums/category_id.dart';
import 'package:outalma_app/src/domain/enums/gender.dart';
import 'package:outalma_app/src/domain/enums/price_type.dart';
import 'package:outalma_app/src/domain/models/public_profile.dart';
import 'package:outalma_app/src/domain/models/service.dart';
import 'package:outalma_app/src/features/service/service_detail_page.dart';

class _FakeAuthNotifier extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthUnauthenticated();
}

final _fakeService = Service(
  id: 'svc_test',
  providerId: 'prov_1',
  categoryId: CategoryId.menage,
  title: 'Ménage à domicile',
  photos: [],
  priceType: PriceType.fixed,
  price: 5000, // 50.00€ in cents
  published: true,
  serviceZones: [],
  createdAt: DateTime(2024, 1, 1),
  updatedAt: DateTime(2024, 1, 1),
);

Widget _wrap({Service? service, PublicProfile? provider}) => ProviderScope(
  overrides: [
    authNotifierProvider.overrideWith(() => _FakeAuthNotifier()),
    activeModeProvider.overrideWith((_) => ActiveMode.client),
    serviceDetailProvider(
      'svc_test',
    ).overrideWith((_) => Stream.value(service ?? _fakeService)),
    publicProfileByIdProvider('prov_1').overrideWith(
      (_) => provider == null ? const Stream.empty() : Stream.value(provider),
    ),
    reviewsForUserProvider('prov_1').overrideWith((_) => Stream.value([])),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const ServiceDetailPage(serviceId: 'svc_test'),
  ),
);

void main() {
  group('ServiceDetailPage', () {
    testWidgets('smoke - renders without throwing', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      await tester.pump();
      expect(find.byType(ServiceDetailPage), findsOneWidget);
    });

    testWidgets('service title is visible', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      await tester.pump();
      expect(find.text('Ménage à domicile'), findsWidgets);
    });

    testWidgets('book CTA (ElevatedButton) is present for non-owner', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      await tester.pump();
      expect(find.byType(ElevatedButton), findsWidgets);
    });
  });

  group('ServiceDetailPage hero gallery', () {
    Service withPhotos(List<String> photos) => Service(
      id: 'svc_test',
      providerId: 'prov_1',
      categoryId: CategoryId.menage,
      title: 'Ménage à domicile',
      photos: photos,
      priceType: PriceType.fixed,
      price: 5000,
      published: true,
      serviceZones: [],
      createdAt: DateTime(2024, 1, 1),
      updatedAt: DateTime(2024, 1, 1),
    );

    testWidgets('no PageView when service has zero or one photo', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(service: withPhotos([])));
      await tester.pump();
      await tester.pump();
      expect(find.byType(PageView), findsNothing);

      await tester.pumpWidget(
        _wrap(service: withPhotos(['https://example.com/a.jpg'])),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('shows swipeable PageView with dots for multiple photos', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          service: withPhotos([
            'https://example.com/a.jpg',
            'https://example.com/b.jpg',
            'https://example.com/c.jpg',
          ]),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(PageView), findsOneWidget);

      // One indicator dot per photo (AnimatedContainer inside the dots row).
      final dots = tester.widgetList<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect(dots.length, greaterThanOrEqualTo(3));

      // Swiping advances the page without throwing. Use a bounded pump rather
      // than pumpAndSettle: AppNetworkImage shows a perpetual loading spinner
      // for the (never-loading) test image, so pumpAndSettle would never settle.
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(PageView), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------------
  // The provider's declared gender, on the second surface that shows it
  // ---------------------------------------------------------------------------
  group('ServiceDetailPage gender pictogram', () {
    Future<void> pumpWith(WidgetTester tester, PublicProfile? provider) async {
      await tester.pumpWidget(_wrap(provider: provider));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('renders the pictogram of the declared gender', (tester) async {
      await pumpWith(
        tester,
        const PublicProfile(
          id: 'prov_1',
          displayName: 'Awa Cisse',
          gender: Gender.female,
        ),
      );

      expect(find.byIcon(Icons.woman), findsOneWidget);
      expect(find.byIcon(Icons.man), findsNothing);
      // Icon alone here too. The word lives in the semantics label and in the
      // tooltip, never on the screen.
      expect(find.text('Femme'), findsNothing);
    });

    testWidgets('renders NOTHING when the provider declared no gender', (
      tester,
    ) async {
      await pumpWith(
        tester,
        const PublicProfile(id: 'prov_1', displayName: 'Moussa Diallo'),
      );

      expect(find.byIcon(Icons.man), findsNothing);
      expect(find.byIcon(Icons.woman), findsNothing);
      expect(find.text('Moussa Diallo'), findsWidgets);
    });
  });
}
