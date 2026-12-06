import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/domain/booking/bookable_hours.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/models/blocked_slot.dart';
import 'package:outalma_app/src/domain/models/booking.dart';

import '../../helpers/factories.dart';

final _day = DateTime(2026, 12, 10);
final _before = DateTime.utc(2026, 12, 1);

List<int> _hours({
  List<BlockedSlot> blocked = const [],
  List<Booking> bookings = const [],
  DateTime? now,
}) => bookableHours(
  day: _day,
  startHour: 8,
  endHour: 12,
  blocked: blocked,
  bookings: bookings,
  now: now ?? _before,
);

void main() {
  test('the working hours are offered at the Dakar clock', () {
    expect(_hours(), [8, 9, 10, 11]);
  });

  test('hours already past in Dakar are dropped, whatever the device zone', () {
    // 09:30 in Dakar is 10:30 in Paris: 10:00 must still be offered.
    final now = DateTime.utc(2026, 12, 10, 9, 30).toLocal();
    expect(_hours(now: now), [10, 11]);
  });

  test('a timed block removes the hours it covers', () {
    final block = BlockedSlot(
      id: 'b',
      date: DateTime.utc(2026, 12, 10, 9),
      endDate: DateTime.utc(2026, 12, 10, 11),
    );
    expect(_hours(blocked: [block]), [8, 11]);
  });

  test('an active booking takes its hour, as the server 60 min check does', () {
    final booked = makeTestBooking(
      status: BookingStatus.accepted,
      scheduledAt: DateTime.utc(2026, 12, 10, 10),
    );
    expect(_hours(bookings: [booked]), [8, 9, 11]);
  });

  test('a cancelled booking frees its hour', () {
    final cancelled = makeTestBooking(
      status: BookingStatus.cancelled,
      scheduledAt: DateTime.utc(2026, 12, 10, 10),
    );
    expect(_hours(bookings: [cancelled]), [8, 9, 10, 11]);
  });

  group('bookableDays', () {
    List<DateTime> days({List<BlockedSlot> blocked = const []}) => bookableDays(
      first: DateTime(2026, 12, 8),
      count: 4,
      startHour: 8,
      endHour: 12,
      blocked: blocked,
      bookings: const [],
      now: _before,
    );

    test('every day with a free hour is offered', () {
      expect(days(), [
        DateTime(2026, 12, 8),
        DateTime(2026, 12, 9),
        DateTime(2026, 12, 10),
        DateTime(2026, 12, 11),
      ]);
    });

    test('a fully blocked day is left out', () {
      final dayOff = BlockedSlot(
        id: 'off',
        date: DateTime.utc(2026, 12, 9, 12),
      );
      expect(days(blocked: [dayOff]), isNot(contains(DateTime(2026, 12, 9))));
      expect(days(blocked: [dayOff]), hasLength(3));
    });

    test('a day already past in Dakar is left out', () {
      final lateToday = DateTime.utc(2026, 12, 8, 13);
      final list = bookableDays(
        first: DateTime(2026, 12, 8),
        count: 2,
        startHour: 8,
        endHour: 12,
        blocked: const [],
        bookings: const [],
        now: lateToday,
      );
      expect(list, [DateTime(2026, 12, 9)]);
    });
  });
}
