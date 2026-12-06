// Tests for FirestorePhoneShareRepository using FakeFirebaseFirestore.
//
// Covered:
//   - watchShare(bookingId, uid): null when not shared, the share once
//     written, scoped to its booking and uid, streams live updates
//   - share(bookingId, uid, phone): writes document keyed by uid, persists
//     correct phone, does not duplicate on second call (merge semantics)

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/data/repositories/firestore_phone_share_repository.dart';

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  late FakeFirebaseFirestore fakeDb;
  late FirestorePhoneShareRepository repo;

  setUp(() {
    fakeDb = FakeFirebaseFirestore();
    repo = FirestorePhoneShareRepository(fakeDb);
  });

  // -------------------------------------------------------------------------
  // watchShare
  // -------------------------------------------------------------------------

  group('watchShare', () {
    test('is null when the participant has not shared', () async {
      final share = await repo
          .watchShare(bookingId: 'booking_1', uid: 'user_A')
          .first;
      expect(share, isNull);
    });

    test('returns the share of that participant on that booking', () async {
      await repo.share(
        bookingId: 'booking_1',
        uid: 'user_A',
        phone: '+33600000001',
      );
      await repo.share(
        bookingId: 'booking_OTHER',
        uid: 'user_B',
        phone: '+33600000002',
      );

      final a = await repo
          .watchShare(bookingId: 'booking_1', uid: 'user_A')
          .first;
      expect(a?.phone, '+33600000001');
      final b = await repo
          .watchShare(bookingId: 'booking_1', uid: 'user_B')
          .first;
      expect(b, isNull);
    });

    test('streams live updates when a share is added', () async {
      final events = <String?>[];
      final subscription = repo
          .watchShare(bookingId: 'booking_1', uid: 'user_A')
          .listen((share) => events.add(share?.phone));
      addTearDown(subscription.cancel);
      await Future<void>.delayed(Duration.zero);

      await repo.share(
        bookingId: 'booking_1',
        uid: 'user_A',
        phone: '+33600000001',
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(events.first, isNull);
      expect(events.last, '+33600000001');
    });
  });

  // -------------------------------------------------------------------------
  // share
  // -------------------------------------------------------------------------

  group('share', () {
    test('completes without throwing', () async {
      await expectLater(
        repo.share(
          bookingId: 'booking_1',
          uid: 'user_A',
          phone: '+33600000001',
        ),
        completes,
      );
    });

    test('writes document keyed by uid under booking phoneShares', () async {
      await repo.share(
        bookingId: 'booking_1',
        uid: 'user_A',
        phone: '+33600000001',
      );

      final snap = await fakeDb
          .collection('bookings')
          .doc('booking_1')
          .collection('phoneShares')
          .doc('user_A')
          .get();

      expect(snap.exists, isTrue);
      expect(snap.data()?['phone'], '+33600000001');
    });

    test('persists the phone number correctly', () async {
      await repo.share(
        bookingId: 'booking_1',
        uid: 'user_B',
        phone: '+22170000099',
      );

      final snap = await fakeDb
          .collection('bookings')
          .doc('booking_1')
          .collection('phoneShares')
          .doc('user_B')
          .get();

      expect(snap.data()?['phone'], '+22170000099');
    });

    test(
      'uses merge semantics — second call does not remove createdAt',
      () async {
        await repo.share(
          bookingId: 'booking_1',
          uid: 'user_A',
          phone: '+33600000001',
        );

        // Second call with same uid (idempotent)
        await repo.share(
          bookingId: 'booking_1',
          uid: 'user_A',
          phone: '+33600000001',
        );

        final snap = await fakeDb
            .collection('bookings')
            .doc('booking_1')
            .collection('phoneShares')
            .doc('user_A')
            .get();

        expect(snap.exists, isTrue);
        expect(snap.data()?.containsKey('createdAt'), isTrue);
      },
    );

    test('each uid gets its own document', () async {
      await repo.share(
        bookingId: 'booking_1',
        uid: 'user_A',
        phone: '+33600000001',
      );
      await repo.share(
        bookingId: 'booking_1',
        uid: 'user_B',
        phone: '+22170000002',
      );

      final snap = await fakeDb
          .collection('bookings')
          .doc('booking_1')
          .collection('phoneShares')
          .get();

      expect(snap.docs.length, 2);
    });
  });

  group('withdraw', () {
    test('removes only the current user share', () async {
      await repo.share(
        bookingId: 'booking_1',
        uid: 'user_A',
        phone: '+33600000001',
      );
      await repo.share(
        bookingId: 'booking_1',
        uid: 'user_B',
        phone: '+33600000002',
      );

      await repo.withdraw(bookingId: 'booking_1', uid: 'user_A');

      expect(
        await repo.watchShare(bookingId: 'booking_1', uid: 'user_A').first,
        isNull,
      );
      expect(
        await repo.watchShare(bookingId: 'booking_1', uid: 'user_B').first,
        isNotNull,
      );
    });
  });
}
