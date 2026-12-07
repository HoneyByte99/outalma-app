// Clearing the notifications list: one by swipe, or all at once once read.
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/app/router.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/data/firestore/firestore_collections.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/models/app_notification.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/features/notifications/notifications_page.dart';

class _AuthenticatedNotifier extends AuthNotifier {
  _AuthenticatedNotifier(this._user);
  final AppUser _user;

  @override
  Future<AuthState> build() async => AuthAuthenticated(_user);
}

AppUser _makeUser() => AppUser(
  id: 'uid-1',
  displayName: 'Alice',
  email: 'alice@test.com',
  country: 'FR',
  activeMode: ActiveMode.client,
  createdAt: DateTime(2024, 1, 1).toUtc(),
);

void main() {
  late FakeFirebaseFirestore fakeDb;
  late AppUser user;

  setUp(() {
    fakeDb = FakeFirebaseFirestore();
    user = _makeUser();
  });

  Future<void> write(String id, {required bool read}) =>
      FirestoreCollections.notifications(db: fakeDb, uid: user.id)
          .doc(id)
          .set(
            AppNotification(
              id: id,
              type: 'booking_accepted',
              title: 'Titre $id',
              body: 'Corps',
              read: read,
              createdAt: DateTime(2024, 6, 1).toUtc(),
              audience: 'client',
            ),
          );

  Future<List<String>> remaining() async {
    final snap = await FirestoreCollections.notifications(
      db: fakeDb,
      uid: user.id,
    ).get();
    return snap.docs.map((d) => d.id).toList()..sort();
  }

  Widget wrap() {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const NotificationsPage()),
      ],
    );
    return ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(() => _AuthenticatedNotifier(user)),
        firestoreProvider.overrideWithValue(fakeDb),
        routerProvider.overrideWithValue(router),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        locale: const Locale('fr'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
  }

  testWidgets('a swipe deletes one notification', (tester) async {
    await write('n1', read: true);
    await write('n2', read: true);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    await tester.drag(find.text('Titre n1'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(await remaining(), ['n2']);
    expect(find.text('Titre n1'), findsNothing);
  });

  testWidgets(
    'with nothing unread, the action clears the list after a confirmation',
    (tester) async {
      await write('n1', read: true);
      await write('n2', read: true);
      await tester.pumpWidget(wrap());
      await tester.pumpAndSettle();

      expect(find.text('Tout lire'), findsNothing);
      await tester.tap(find.byKey(const Key('notifications-clear-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('notifications-clear-confirm')));
      await tester.pumpAndSettle();

      expect(await remaining(), isEmpty);
    },
  );

  testWidgets(
    'while something is unread, the action reads all and clears nothing',
    (tester) async {
      await write('n1', read: false);
      await tester.pumpWidget(wrap());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('notifications-clear-all')), findsNothing);
      await tester.tap(find.text('Tout lire'));
      await tester.pumpAndSettle();

      expect(await remaining(), ['n1']);
      expect(find.byKey(const Key('notifications-clear-all')), findsOneWidget);
    },
  );
}
