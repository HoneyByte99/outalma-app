// Home pushes the sign-in screen, and go_router does not redirect a pushed
// route: the screen itself must leave once the session opens.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/application/theme/theme_provider.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/features/auth/sign_in_page.dart';
import 'package:outalma_app/src/features/auth/sign_up_page.dart';

class _Auth extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthUnauthenticated();

  void open() => state = AsyncData(
    AuthAuthenticated(
      AppUser(
        id: 'u1',
        displayName: 'Test',
        email: 'u1@test.example',
        country: 'SN',
        activeMode: ActiveMode.client,
        createdAt: DateTime.utc(2026),
      ),
    ),
  );
}

class _Light extends ThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.light;
}

void main() {
  Future<_Auth> pumpPushed(WidgetTester tester, List<String> pushes) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.resetPhysicalSize);
    final auth = _Auth();
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, __) => const Text('HOME')),
        GoRoute(path: '/sign-in', builder: (_, __) => const SignInPage()),
        GoRoute(path: '/sign-up', builder: (_, __) => const SignUpPage()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authNotifierProvider.overrideWith(() => auth),
          themeModeProvider.overrideWith(_Light.new),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          locale: const Locale('fr'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final p in pushes) {
      unawaited(router.push<void>(p));
      await tester.pumpAndSettle();
    }
    return auth;
  }

  testWidgets('sign-in pushed from home goes home once signed in', (t) async {
    final auth = await pumpPushed(t, ['/sign-in']);
    expect(find.byType(SignInPage), findsOneWidget);
    auth.open();
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(SignInPage), findsNothing);
  });

  testWidgets('sign-up pushed over sign-in leaves both', (t) async {
    final auth = await pumpPushed(t, ['/sign-in', '/sign-up']);
    auth.open();
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(SignUpPage), findsNothing);
    expect(find.byType(SignInPage), findsNothing);
  });
}
