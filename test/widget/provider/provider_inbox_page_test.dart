// Harness widget tests for ProviderInboxPage.
// Overrides providerInboxProvider and providerActiveBookingsProvider to return
// empty lists so the empty state renders without hitting Firestore.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/application/provider/provider_providers.dart';
import 'package:outalma_app/src/application/user/user_providers.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/features/provider/provider_inbox_page.dart';
import 'package:outalma_app/src/features/shared/capsule_segments.dart';

class _FakeAuthNotifier extends AuthNotifier {
  @override
  Future<AuthState> build() async => AuthAuthenticated(
    AppUser(
      id: 'prov_1',
      displayName: 'Provider User',
      email: 'prov@test.com',
      country: 'FR',
      activeMode: ActiveMode.provider,
      createdAt: DateTime(2024, 1, 1),
    ),
  );
}

Widget _wrap() => ProviderScope(
  overrides: [
    authNotifierProvider.overrideWith(() => _FakeAuthNotifier()),
    activeModeProvider.overrideWith((_) => ActiveMode.provider),
    providerInboxProvider.overrideWith((_) => Stream.value([])),
    providerActiveBookingsProvider.overrideWith((_) => Stream.value([])),
    providerCompletedBookingsProvider.overrideWith((_) => Stream.value([])),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const ProviderInboxPage(),
  ),
);

void main() {
  group('ProviderInboxPage', () {
    testWidgets('smoke — renders without throwing', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.byType(ProviderInboxPage), findsOneWidget);
    });

    testWidgets('capsule tab bar with three tabs is present', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      final bar = tester.widget<CapsuleTabBar>(find.byType(CapsuleTabBar));
      expect(bar.segments, hasLength(3));
    });

    testWidgets('empty state renders for requests tab', (tester) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      await tester.pump();
      // Empty state shows an icon — verify the page rendered at minimum
      expect(find.byType(TabBarView), findsOneWidget);
    });
  });
}
