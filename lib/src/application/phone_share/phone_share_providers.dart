import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/auth/auth_providers.dart';
import '../../data/repositories/firestore_phone_share_repository.dart';
import '../../domain/models/phone_share.dart';
import '../../domain/repositories/phone_share_repository.dart';

final phoneShareRepositoryProvider = Provider<PhoneShareRepository>((ref) {
  return FirestorePhoneShareRepository(ref.watch(firestoreProvider));
});

/// One participant's phone share on a booking, null when not shared.
final phoneShareProvider = StreamProvider.autoDispose
    .family<PhoneShare?, ({String bookingId, String uid})>((ref, key) {
      return ref
          .watch(phoneShareRepositoryProvider)
          .watchShare(bookingId: key.bookingId, uid: key.uid);
    });
