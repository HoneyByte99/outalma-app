import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/auth/auth_providers.dart';
import '../../data/repositories/firestore_phone_share_repository.dart';
import '../../domain/models/phone_share.dart';
import '../../domain/repositories/phone_share_repository.dart';

final phoneShareRepositoryProvider = Provider<PhoneShareRepository>((ref) {
  return FirestorePhoneShareRepository(ref.watch(firestoreProvider));
});

/// All phone shares for a booking.
final phoneSharesProvider = StreamProvider.autoDispose
    .family<List<PhoneShare>, String>((ref, bookingId) {
      return ref.watch(phoneShareRepositoryProvider).watchForBooking(bookingId);
    });
