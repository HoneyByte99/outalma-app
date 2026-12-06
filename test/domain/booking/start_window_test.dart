import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/domain/booking/start_window.dart';

void main() {
  final appointment = DateTime.utc(2026, 12, 8, 10);

  test('the start opens one hour before the appointment', () {
    expect(startOpensAt(appointment), DateTime.utc(2026, 12, 8, 9));
  });

  test('too early before the window, allowed from its opening on', () {
    expect(
      canStartService(appointment, DateTime.utc(2026, 12, 8, 8, 59)),
      isFalse,
    );
    expect(canStartService(appointment, DateTime.utc(2026, 12, 8, 9)), isTrue);
    expect(canStartService(appointment, DateTime.utc(2026, 12, 9)), isTrue);
  });

  test('the rule compares instants, whatever the device zone', () {
    final now = DateTime.utc(2026, 12, 8, 9, 30).toLocal();
    expect(canStartService(appointment, now), isTrue);
  });

  test('a booking without appointment can start at any time', () {
    expect(startOpensAt(null), isNull);
    expect(canStartService(null, DateTime.utc(2000)), isTrue);
  });
}
