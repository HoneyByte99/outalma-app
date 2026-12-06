import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/models/booking.dart';
import 'package:outalma_app/src/domain/review/review_window.dart';

Booking _booking(BookingStatus status, {DateTime? doneAt}) => Booking(
  id: 'b',
  customerId: 'c',
  providerId: 'p',
  serviceId: 's',
  status: status,
  requestMessage: '',
  createdAt: DateTime.utc(2026, 1, 1),
  doneAt: doneAt,
);

void main() {
  final done = DateTime.utc(2026, 3, 1, 10);

  test('open during the 14 days after the end', () {
    final b = _booking(BookingStatus.done, doneAt: done);
    expect(canReviewBooking(b, done.add(const Duration(days: 13))), isTrue);
  });

  test('closed once the 14 days have passed', () {
    final b = _booking(BookingStatus.done, doneAt: done);
    expect(canReviewBooking(b, done.add(kReviewWindow)), isFalse);
  });

  test('a done booking without doneAt stays open, like the rule', () {
    expect(canReviewBooking(_booking(BookingStatus.done), done), isTrue);
  });

  test('never before the service is done', () {
    expect(canReviewBooking(_booking(BookingStatus.inProgress), done), isFalse);
  });
}
