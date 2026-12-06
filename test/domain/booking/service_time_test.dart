import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/domain/booking/service_time.dart';

// Run under a device zone other than Dakar (TZ=Europe/Paris) to catch drift.
void main() {
  test('10:00 picked on a device anywhere is 10:00 UTC, Dakar time', () {
    final t = serviceInstant(2026, 12, 8, 10);
    expect(t, DateTime.utc(2026, 12, 8, 10));
    expect(t.isUtc, isTrue);
  });

  test('a device-local instant reads back at the Dakar clock', () {
    final instant = DateTime.utc(2026, 12, 8, 10).toLocal();
    final dakar = toServiceTime(instant);
    expect(dakar.hour, 10);
    expect(dakar.day, 8);
  });

  test('the service day follows Dakar, not the device', () {
    final lateEvening = DateTime.utc(2026, 12, 8, 23, 30);
    expect(isOnServiceDay(lateEvening, DateTime(2026, 12, 8)), isTrue);
    expect(isOnServiceDay(lateEvening, DateTime(2026, 12, 9)), isFalse);
  });

  test('serviceNow reads the given instant at the Dakar clock', () {
    final now = DateTime.utc(2026, 12, 8, 7, 15);
    expect(serviceNow(now.toLocal()), now);
  });
}
