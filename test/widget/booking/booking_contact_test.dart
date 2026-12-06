import 'dart:async';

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
import 'package:outalma_app/src/application/booking/booking_providers.dart';
import 'package:outalma_app/src/application/phone_share/phone_share_providers.dart';
import 'package:outalma_app/src/application/review/review_providers.dart';
import 'package:outalma_app/src/application/service/service_providers.dart';
import 'package:outalma_app/src/application/user/public_profile_providers.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/domain/models/phone_share.dart';
import 'package:outalma_app/src/domain/models/public_profile.dart';
import 'package:outalma_app/src/domain/repositories/phone_share_repository.dart';
import 'package:outalma_app/src/features/booking/booking_detail_page.dart';

import '../../helpers/factories.dart';

class _MockShares extends Mock implements PhoneShareRepository {}

const _myPhone = '+221770000001';

class _ClientAuth extends AuthNotifier {
  @override
  Future<AuthState> build() async => AuthAuthenticated(
    AppUser(
      id: 'customer-001',
      displayName: 'Awa Diop',
      email: 'c@test.com',
      country: 'SN',
      phoneE164: _myPhone,
      activeMode: ActiveMode.client,
      createdAt: DateTime(2024, 1, 1),
    ),
  );
}

PhoneShare _share(String uid, String phone) =>
    PhoneShare(uid: uid, phone: phone, createdAt: DateTime.utc(2026, 12, 6));

/// The booking's shares as the test sets them; each watcher sees the latest
/// list first, then every change.
class _Shares {
  _Shares([this._latest = const []]);

  List<PhoneShare> _latest;
  final _changes = StreamController<List<PhoneShare>>.broadcast();

  Stream<PhoneShare?> watch(String uid) async* {
    PhoneShare? pick(List<PhoneShare> l) =>
        l.where((s) => s.uid == uid).firstOrNull;
    yield pick(_latest);
    yield* _changes.stream.map(pick);
  }

  void set(List<PhoneShare> shares) {
    _latest = shares;
    _changes.add(shares);
  }

  Future<void> close() => _changes.close();
}

Widget _page({
  required BookingStatus status,
  required _Shares shares,
  required PhoneShareRepository repo,
  Map<String, Object?>? address,
}) {
  final booking = makeTestBooking(
    status: status,
  ).copyWith(addressSnapshot: address);
  return ProviderScope(
    overrides: [
      authNotifierProvider.overrideWith(() => _ClientAuth()),
      firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
      bookingDetailProvider(
        booking.id,
      ).overrideWith((_) => Stream.value(booking)),
      serviceDetailProvider(
        booking.serviceId,
      ).overrideWith((_) => Stream.value(null)),
      publicProfileByIdProvider.overrideWith(
        (_, id) => Stream.value(
          id == 'provider-001'
              ? const PublicProfile(
                  id: 'provider-001',
                  displayName: 'Moussa Ndiaye',
                )
              : null,
        ),
      ),
      phoneShareProvider.overrideWith((_, key) => shares.watch(key.uid)),
      phoneShareRepositoryProvider.overrideWithValue(repo),
      myReviewForBookingProvider(
        booking.id,
      ).overrideWith((_) => Stream.value(null)),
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
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _showContact(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Coordonnées'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await _settle(tester);
}

void main() {
  late _MockShares repo;

  setUp(() {
    repo = _MockShares();
    when(
      () => repo.share(
        bookingId: any(named: 'bookingId'),
        uid: any(named: 'uid'),
        phone: any(named: 'phone'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => repo.withdraw(
        bookingId: any(named: 'bookingId'),
        uid: any(named: 'uid'),
      ),
    ).thenAnswer((_) async {});
  });

  testWidgets('the lines name whose number they are about', (tester) async {
    await tester.pumpWidget(
      _page(status: BookingStatus.accepted, shares: _Shares(), repo: repo),
    );
    await _settle(tester);
    await _showContact(tester);

    expect(find.textContaining('Numéro de Moussa'), findsOneWidget);
    expect(find.textContaining('pas encore partagé'), findsOneWidget);
    expect(find.text('Partager mon numéro avec Moussa'), findsOneWidget);
  });

  testWidgets('sharing asks first, and cancel shares nothing', (tester) async {
    await tester.pumpWidget(
      _page(status: BookingStatus.accepted, shares: _Shares(), repo: repo),
    );
    await _settle(tester);
    await _showContact(tester);

    await tester.tap(find.byKey(const Key('booking-share-phone')));
    await _settle(tester);
    expect(find.text('Partager votre numéro ?'), findsOneWidget);
    // The number is shown grouped, as the other person will read it.
    expect(
      find.textContaining('+221\u00a077\u00a0000\u00a000\u00a001'),
      findsOneWidget,
    );

    await tester.tap(find.text('Annuler'));
    await _settle(tester);
    verifyNever(
      () => repo.share(
        bookingId: any(named: 'bookingId'),
        uid: any(named: 'uid'),
        phone: any(named: 'phone'),
      ),
    );

    await tester.tap(find.byKey(const Key('booking-share-phone')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('booking-share-phone-confirm')));
    await _settle(tester);
    verify(
      () => repo.share(
        bookingId: 'booking-001',
        uid: 'customer-001',
        phone: _myPhone,
      ),
    ).called(1);
  });

  testWidgets('a shared number can be withdrawn', (tester) async {
    await tester.pumpWidget(
      _page(
        status: BookingStatus.accepted,
        shares: _Shares([_share('customer-001', _myPhone)]),
        repo: repo,
      ),
    );
    await _settle(tester);
    await _showContact(tester);

    expect(find.text('Votre numéro est partagé avec Moussa'), findsOneWidget);
    await tester.tap(find.byKey(const Key('booking-stop-sharing-phone')));
    await _settle(tester);
    verify(
      () => repo.withdraw(bookingId: 'booking-001', uid: 'customer-001'),
    ).called(1);
    expect(find.text("Votre numéro n'est plus partagé."), findsOneWidget);
  });

  testWidgets('after the end, no share is offered but withdrawing stays', (
    tester,
  ) async {
    final shares = _Shares([_share('provider-001', '+221770000002')]);
    addTearDown(shares.close);
    await tester.pumpWidget(
      _page(status: BookingStatus.done, shares: shares, repo: repo),
    );
    await _settle(tester);
    await _showContact(tester);

    expect(find.byKey(const Key('booking-share-phone')), findsNothing);
    expect(find.byKey(const Key('booking-add-phone')), findsNothing);
    // The other person's number stays readable, grouped.
    expect(find.text('+221 77 000 00 02'), findsOneWidget);

    shares.set([
      _share('provider-001', '+221770000002'),
      _share('customer-001', _myPhone),
    ]);
    await _settle(tester);
    expect(find.byKey(const Key('booking-stop-sharing-phone')), findsOneWidget);
  });

  testWidgets('the client sees the address without a way or a distance', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(
        status: BookingStatus.accepted,
        shares: _Shares(),
        repo: repo,
        address: {'address': 'Mermoz, Dakar', 'lat': 14.7, 'lng': -17.47},
      ),
    );
    await _settle(tester);
    await tester.scrollUntilVisible(
      find.text('Mermoz, Dakar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byIcon(Icons.directions_outlined), findsNothing);
    expect(find.byIcon(Icons.straighten_outlined), findsNothing);
  });
}
