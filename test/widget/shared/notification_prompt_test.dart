import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/notification/notification_providers.dart';
import 'package:outalma_app/src/features/shared/notification_prompt.dart';

late WidgetRef _ref;

Widget _app(AuthorizationStatus status) => ProviderScope(
  overrides: [
    notificationStatusReaderProvider.overrideWithValue(() async => status),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('fr'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Consumer(
      builder: (context, ref, _) {
        _ref = ref;
        return Scaffold(
          body: TextButton(
            onPressed: () =>
                askForNotificationsInContext(context, ref, message: 'Pourquoi'),
            child: const Text('go'),
          ),
        );
      },
    ),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('explains first, and allows the OS prompt on yes', (
    tester,
  ) async {
    await tester.pumpWidget(_app(AuthorizationStatus.notDetermined));
    await tester.tap(find.text('go'));
    await _settle(tester);
    expect(find.text('Être prévenu ?'), findsOneWidget);
    expect(_ref.read(notificationPromptAllowedProvider), isFalse);
    await tester.tap(find.byKey(const Key('notif-prompt-allow')));
    await _settle(tester);
    expect(_ref.read(notificationPromptAllowedProvider), isTrue);
  });

  testWidgets('later is respected for the session', (tester) async {
    await tester.pumpWidget(_app(AuthorizationStatus.notDetermined));
    await tester.tap(find.text('go'));
    await _settle(tester);
    await tester.tap(find.text('Plus tard'));
    await _settle(tester);
    await tester.tap(find.text('go'));
    await _settle(tester);
    expect(find.text('Être prévenu ?'), findsNothing);
    expect(_ref.read(notificationPromptAllowedProvider), isFalse);
  });

  testWidgets('asks nothing once the system was answered', (tester) async {
    await tester.pumpWidget(_app(AuthorizationStatus.denied));
    await tester.tap(find.text('go'));
    await _settle(tester);
    expect(find.text('Être prévenu ?'), findsNothing);
  });
}
