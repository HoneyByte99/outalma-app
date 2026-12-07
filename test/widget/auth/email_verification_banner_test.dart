import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/features/auth/email_verification_banner.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

class _MockUserInfo extends Mock implements UserInfo {}

class _Fixed extends AuthNotifier {
  _Fixed(this._state);
  final AuthState _state;
  @override
  Future<AuthState> build() async => _state;
}

void main() {
  late _MockFirebaseAuth auth;

  setUp(() {
    auth = _MockFirebaseAuth();
    final info = _MockUserInfo();
    when(() => info.providerId).thenReturn('password');
    final user = _MockUser();
    when(() => user.uid).thenReturn('u1');
    when(() => user.emailVerified).thenReturn(false);
    when(() => user.providerData).thenReturn([info]);
    when(() => user.reload()).thenAnswer((_) async {});
    when(() => auth.currentUser).thenReturn(user);
  });

  Future<void> pump(WidgetTester tester, AuthState state) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(auth),
          authNotifierProvider.overrideWith(() => _Fixed(state)),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('fr'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: EmailVerificationBanner()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  AppUser user(String id) => AppUser(
    id: id,
    displayName: 'Sophie',
    email: 'sophie@test.example',
    country: 'SN',
    activeMode: ActiveMode.client,
    createdAt: DateTime.utc(2026),
  );

  testWidgets('asks the signed-in account to verify its address', (t) async {
    await pump(t, AuthAuthenticated(user('u1')));
    expect(find.text('Renvoyer'), findsOneWidget);
  });

  testWidgets('says nothing to a guest, whatever Firebase holds', (t) async {
    await pump(t, const AuthUnauthenticated());
    expect(find.text('Renvoyer'), findsNothing);
  });

  testWidgets('says nothing about another account\'s session', (t) async {
    await pump(t, AuthAuthenticated(user('someone-else')));
    expect(find.text('Renvoyer'), findsNothing);
  });
}
