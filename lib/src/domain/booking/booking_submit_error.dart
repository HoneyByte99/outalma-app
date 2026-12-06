/// Classification of a `createBooking` refusal into an actionable kind, pure
/// and testable, on the same footing as `classifyIdentitySubmitError`
/// (`identity_submit_error.dart`): the client branches on a stable
/// `details.code`, never on `e.message` prose.
///
/// Two refusals carry a code: the zone-coverage gate and the slot already
/// taken (the client cannot see other clients' bookings, so only the server
/// knows). Everything else stays on the `e.message` fallback.
library;

enum BookingSubmitErrorKind {
  /// The address failed the server's zone-coverage gate. Identified by
  /// `details.code == 'BOOKING_OUTSIDE_ZONES'`.
  outsideZones,

  /// Another booking holds this time. `details.code == 'BOOKING_SLOT_TAKEN'`.
  slotTaken,

  /// Unclassified: the caller falls back to the raw server message.
  unknown,
}

/// Classifies a `createBooking` refusal from its stable [detailsCode].
BookingSubmitErrorKind classifyBookingSubmitError({String? detailsCode}) {
  return switch (detailsCode) {
    'BOOKING_OUTSIDE_ZONES' => BookingSubmitErrorKind.outsideZones,
    'BOOKING_SLOT_TAKEN' => BookingSubmitErrorKind.slotTaken,
    _ => BookingSubmitErrorKind.unknown,
  };
}
