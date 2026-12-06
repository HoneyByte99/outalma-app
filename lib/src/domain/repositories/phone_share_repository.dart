import '../models/phone_share.dart';

abstract interface class PhoneShareRepository {
  /// Watch one participant's share on a booking; null when not shared or
  /// not readable (a blocked pair cannot read each other's number).
  Stream<PhoneShare?> watchShare({
    required String bookingId,
    required String uid,
  });

  /// Share a phone number for the current user in the context of a booking.
  Future<void> share({
    required String bookingId,
    required String uid,
    required String phone,
  });

  /// Stop sharing the current user's phone number on a booking.
  Future<void> withdraw({required String bookingId, required String uid});
}
