import '../models/booking.dart';

/// Requests in the order they need an answer: the nearest appointment first,
/// then those without one, newest first.
int byAppointment(Booking a, Booking b) {
  final x = a.scheduledAt;
  final y = b.scheduledAt;
  if (x != null && y != null) return x.compareTo(y);
  if (x != null) return -1;
  if (y != null) return 1;
  return b.createdAt.compareTo(a.createdAt);
}
