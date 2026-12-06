import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/application/auth/phone_otp_port.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/features/profile/change_phone_sheet.dart';

const _newPhone = '+221770000001';
const _oldPhone = '+221779998877';

class _FakeAuth extends AuthNotifier {
  _FakeAuth({this.phone, this.stale = false, this.password = true});

  final String? phone;
  bool stale;
  final bool password;
  Exception? changeError;
  final sent = <String>[];
  final changes = <String>[];
  final reauthPasswords = <String>[];
  final reauthCodes = <String>[];

  @override
  Future<AuthState> build() async => AuthAuthenticated(
    AppUser(
      id: 'me',
      displayName: 'Me',
      email: 'me@test.dev',
      phoneE164: phone,
      country: 'SN',
      activeMode: ActiveMode.client,
      createdAt: DateTime(2024, 1, 1),
    ),
  );

  @override
  Future<bool> needsRecentLogin() async => stale;

  @override
  bool get hasPasswordSignIn => password;

  @override
  Future<OtpRequestOutcome> requestPhoneOtp(String phoneE164) async {
    sent.add(phoneE164);
    return const OtpRequestOutcome(retryAfterMs: 0);
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    reauthPasswords.add(password);
    stale = false;
  }

  @override
  Future<PhoneSignInResult> phoneSignInWithOtp(String p, String code) async {
    reauthCodes.add('$p $code');
    stale = false;
    return const PhoneSignInResult(signedIn: true);
  }

  @override
  Future<void> changeMyPhone(String phoneE164, String code) async {
    final e = changeError;
    if (e != null) throw e;
    changes.add('$phoneE164 $code');
  }
}

void main() {
  bool? result;

  Future<void> open(WidgetTester tester, _FakeAuth auth) async {
    result = null;
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authNotifierProvider.overrideWith(() => auth)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('fr'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                ref.watch(authNotifierProvider);
                return TextButton(
                  onPressed: () async =>
                      result = await showChangePhoneSheet(context),
                  child: const Text('open'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> typeNumberAndSend(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).first, '770000001');
    await tester.tap(find.text('Recevoir le code'));
    await tester.pumpAndSettle();
  }

  testWidgets('a fresh session adds a number with one code', (tester) async {
    final auth = _FakeAuth();
    await open(tester, auth);
    expect(find.text('Ajouter un numéro'), findsOneWidget);

    await typeNumberAndSend(tester);
    expect(auth.sent, [_newPhone]);

    await tester.enterText(
      find.byKey(const Key('change-phone-code')),
      '123456',
    );
    await tester.pumpAndSettle();
    expect(auth.changes, ['$_newPhone 123456']);
    expect(result, isTrue);
  });

  testWidgets('an old session proves the password before any code', (
    tester,
  ) async {
    final auth = _FakeAuth(phone: _oldPhone, stale: true);
    await open(tester, auth);
    await typeNumberAndSend(tester);
    expect(auth.sent, isEmpty);
    expect(find.text("Confirmez qu'il s'agit bien de vous"), findsOneWidget);

    await tester.enterText(find.byKey(const Key('reauth-password')), 'secret');
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();
    expect(auth.reauthPasswords, ['secret']);
    expect(auth.sent, [_newPhone]);
  });

  testWidgets('a phone account proves itself with a code on its number', (
    tester,
  ) async {
    final auth = _FakeAuth(phone: _oldPhone, stale: true, password: false);
    await open(tester, auth);
    await typeNumberAndSend(tester);
    expect(auth.sent, [_oldPhone]);

    await tester.enterText(
      find.byKey(const Key('change-phone-code')),
      '111111',
    );
    await tester.pumpAndSettle();
    expect(auth.reauthCodes, ['$_oldPhone 111111']);
    expect(auth.sent, [_oldPhone, _newPhone]);
  });

  testWidgets('a number held by someone else is refused in the sheet', (
    tester,
  ) async {
    final auth = _FakeAuth()..changeError = PhoneTakenException();
    await open(tester, auth);
    await typeNumberAndSend(tester);
    await tester.enterText(
      find.byKey(const Key('change-phone-code')),
      '123456',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Ce numéro de téléphone est déjà utilisé.'),
      findsOneWidget,
    );
    expect(result, isNull);
  });

  testWidgets('the current number is refused without sending a code', (
    tester,
  ) async {
    final auth = _FakeAuth(phone: _newPhone);
    await open(tester, auth);
    expect(find.text('Changer de numéro'), findsOneWidget);
    await typeNumberAndSend(tester);
    expect(auth.sent, isEmpty);
    expect(find.text("C'est déjà votre numéro."), findsOneWidget);
  });
}
