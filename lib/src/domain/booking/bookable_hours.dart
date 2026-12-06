import '../models/blocked_slot.dart';
import '../enums/booking_status.dart';
import '../models/booking.dart';
import 'service_time.dart';

/// Minimum gap between two bookings of the same provider, as the server checks.
const Duration kBookingSpacing = Duration(minutes: 60);

const _occupying = {
  BookingStatus.requested,
  BookingStatus.accepted,
  BookingStatus.inProgress,
};

/// Start hours a client can book on [day] (its year, month and day fields) at
/// the service location: the working hours from [startHour] to [endHour],
/// minus past hours, blocked periods and hours within [kBookingSpacing] of an
/// active booking in [bookings].
List<int> bookableHours({
  required DateTime day,
  required int startHour,
  required int endHour,
  required List<BlockedSlot> blocked,
  required List<Booking> bookings,
  required DateTime now,
}) {
  final hours = <int>[];
  for (var h = startHour; h < endHour; h++) {
    final slot = serviceInstant(day.year, day.month, day.day, h);
    if (slot.isBefore(now)) continue;
    if (blocked.any((s) => s.blocksStart(toServiceTime(slot)))) continue;
    final clash = bookings.any(
      (b) =>
          b.scheduledAt != null &&
          _occupying.contains(b.status) &&
          b.scheduledAt!.difference(slot).abs() < kBookingSpacing,
    );
    if (clash) continue;
    hours.add(h);
  }
  return hours;
}

/// The days, from [first] for [count] days, that still have at least one
/// bookable hour, as date-only DateTimes (the calendar's own day values).
List<DateTime> bookableDays({
  required DateTime first,
  required int count,
  required int startHour,
  required int endHour,
  required List<BlockedSlot> blocked,
  required List<Booking> bookings,
  required DateTime now,
}) {
  final days = <DateTime>[];
  for (var i = 0; i < count; i++) {
    final day = DateTime(first.year, first.month, first.day + i);
    final hours = bookableHours(
      day: day,
      startHour: startHour,
      endHour: endHour,
      blocked: blocked,
      bookings: bookings,
      now: now,
    );
    if (hours.isNotEmpty) days.add(day);
  }
  return days;
}
