import '../enums/booking_status.dart';
import '../models/booking.dart';

/// Reviews close this long after the end of a service, as the rules enforce.
const Duration kReviewWindow = Duration(days: 14);

/// Whether a review may still be left on [booking] at [now]. A booking done
/// before doneAt existed stays open, as on the server.
bool canReviewBooking(Booking booking, DateTime now) {
  if (booking.status != BookingStatus.done) return false;
  final doneAt = booking.doneAt;
  return doneAt == null || now.isBefore(doneAt.add(kReviewWindow));
}
