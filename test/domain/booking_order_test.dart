import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/domain/booking/booking_order.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/models/booking.dart';

Booking _b(String id, {DateTime? at, required DateTime created}) => Booking(
  id: id,
  customerId: 'c',
  providerId: 'p',
  serviceId: 's',
  status: BookingStatus.requested,
  requestMessage: '',
  createdAt: created,
  scheduledAt: at,
);

void main() {
  test('nearest appointment first, then undated newest first', () {
    final list = [
      _b(
        'late',
        at: DateTime.utc(2026, 12, 20),
        created: DateTime.utc(2026, 12, 1),
      ),
      _b('old', created: DateTime.utc(2026, 11, 1)),
      _b(
        'soon',
        at: DateTime.utc(2026, 12, 8),
        created: DateTime.utc(2026, 12, 5),
      ),
      _b('new', created: DateTime.utc(2026, 12, 2)),
    ]..sort(byAppointment);
    expect(list.map((b) => b.id), ['soon', 'late', 'new', 'old']);
  });
}
