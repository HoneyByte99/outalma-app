import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/notification/notification_providers.dart';
import 'package:outalma_app/src/application/provider/provider_providers.dart';
import 'package:outalma_app/src/application/service/service_providers.dart';
import 'package:outalma_app/src/application/user/public_profile_providers.dart';
import 'package:outalma_app/src/application/user/user_providers.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/models/public_profile.dart';
import 'package:outalma_app/src/features/provider/provider_inbox_page.dart';

import '../../helpers/factories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets('a request card names who is asking', (tester) async {
    final request = makeTestBooking(
      scheduledAt: DateTime.now().add(const Duration(days: 1)),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
          activeModeProvider.overrideWith((_) => ActiveMode.provider),
          providerInboxProvider.overrideWith((_) => Stream.value([request])),
          providerActiveBookingsProvider.overrideWith((_) => Stream.value([])),
          providerCompletedBookingsProvider.overrideWith(
            (_) => Stream.value([]),
          ),
          serviceDetailProvider.overrideWith((_, _) => Stream.value(null)),
          publicProfileByIdProvider.overrideWith(
            (_, id) =>
                Stream.value(PublicProfile(id: id, displayName: 'Awa Diop')),
          ),
          notificationStatusReaderProvider.overrideWithValue(
            () async => AuthorizationStatus.authorized,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('fr'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProviderInboxPage(),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('inbox-card-client')), findsOneWidget);
    expect(find.text('Awa Diop'), findsWidgets);
  });
}
