import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/models/phone_share.dart';
import '../../domain/repositories/phone_share_repository.dart';
import '../firestore/firestore_collections.dart';

class FirestorePhoneShareRepository implements PhoneShareRepository {
  const FirestorePhoneShareRepository(this._db);

  final FirebaseFirestore _db;

  @override
  Stream<PhoneShare?> watchShare({
    required String bookingId,
    required String uid,
  }) {
    // One document per participant: the rules check a block per sharer,
    // which a list query cannot do.
    return FirestoreCollections.phoneShares(db: _db, bookingId: bookingId)
        .doc(uid)
        .snapshots()
        .map((snap) => snap.exists ? snap.data() : null)
        .transform(
          StreamTransformer<PhoneShare?, PhoneShare?>.fromHandlers(
            handleError: (Object e, StackTrace st, sink) {
              if (e is FirebaseException && e.code == 'permission-denied') {
                sink.add(null);
              } else {
                sink.addError(e, st);
              }
            },
          ),
        );
  }

  @override
  Future<void> share({
    required String bookingId,
    required String uid,
    required String phone,
  }) async {
    final ref = FirestoreCollections.phoneShares(
      db: _db,
      bookingId: bookingId,
    ).doc(uid);
    await ref.set(
      PhoneShare(uid: uid, phone: phone, createdAt: DateTime.now().toUtc()),
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> withdraw({required String bookingId, required String uid}) {
    return FirestoreCollections.phoneShares(
      db: _db,
      bookingId: bookingId,
    ).doc(uid).delete();
  }
}
