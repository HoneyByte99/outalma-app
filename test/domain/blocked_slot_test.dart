import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/domain/models/blocked_slot.dart';

// Shapes exactly as the provider calendar writes them (UTC wall clock).
BlockedSlot _fullDay(int m, int d) =>
    BlockedSlot(id: 'f', date: DateTime.utc(2026, m, d, 12));

BlockedSlot _multiDay(int m, int d, int days) {
  final last = DateTime.utc(2026, m, d).add(Duration(days: days - 1));
  return BlockedSlot(
    id: 'm',
    date: DateTime.utc(2026, m, d, 12),
    endDate: DateTime.utc(last.year, last.month, last.day, 23, 59),
  );
}

BlockedSlot _timed(int m, int d, int from, int to) => BlockedSlot(
  id: 't',
  date: DateTime.utc(2026, m, d, from),
  endDate: DateTime.utc(2026, m, d, to),
);

void main() {
  group('coversDay', () {
    test('a full day covers that day only', () {
      final s = _fullDay(12, 10);
      expect(s.coversDay(DateTime.utc(2026, 12, 10)), isTrue);
      expect(s.coversDay(DateTime.utc(2026, 12, 9)), isFalse);
      expect(s.coversDay(DateTime.utc(2026, 12, 11)), isFalse);
    });

    // Regression 2026-12-06: the range check marked one day too many.
    test('a 3-day block covers exactly 3 days', () {
      final s = _multiDay(12, 10, 3);
      final covered = [
        for (var d = 8; d <= 14; d++)
          if (s.coversDay(DateTime.utc(2026, 12, d))) d,
      ];
      expect(covered, [10, 11, 12]);
    });

    test('a block of several weeks spans month and year ends', () {
      final s = _multiDay(12, 20, 21);
      expect(s.lastDay, DateTime.utc(2027, 1, 9));
      expect(s.coversDay(DateTime.utc(2026, 12, 31)), isTrue);
      expect(s.coversDay(DateTime.utc(2027, 1, 9)), isTrue);
      expect(s.coversDay(DateTime.utc(2027, 1, 10)), isFalse);
    });

    test('a local day from the booking sheet is read by its date', () {
      final s = _multiDay(12, 10, 3);
      expect(s.coversDay(DateTime(2026, 12, 12, 23)), isTrue);
      expect(s.coversDay(DateTime(2026, 12, 13, 0, 30)), isFalse);
    });
  });

  group('blocksStart', () {
    // Regression 2026-12-06: the first morning of a multi-day block was
    // bookable, because the block only started at 12:00 UTC.
    test('a multi-day block blocks every hour of its first day', () {
      final s = _multiDay(12, 10, 3);
      expect(s.blocksStart(DateTime(2026, 12, 10, 8)), isTrue);
      expect(s.blocksStart(DateTime(2026, 12, 12, 19)), isTrue);
      expect(s.blocksStart(DateTime(2026, 12, 13, 8)), isFalse);
    });

    test('a timed block blocks its hours, end excluded', () {
      final s = _timed(12, 10, 9, 12);
      expect(s.blocksStart(DateTime(2026, 12, 10, 8)), isFalse);
      expect(s.blocksStart(DateTime(2026, 12, 10, 9)), isTrue);
      expect(s.blocksStart(DateTime(2026, 12, 10, 11)), isTrue);
      expect(s.blocksStart(DateTime(2026, 12, 10, 12)), isFalse);
      expect(s.blocksStart(DateTime(2026, 12, 11, 10)), isFalse);
    });

    test('a full day blocks all its hours', () {
      final s = _fullDay(12, 10);
      expect(s.blocksStart(DateTime(2026, 12, 10, 7)), isTrue);
      expect(s.blocksStart(DateTime(2026, 12, 11, 7)), isFalse);
    });
  });

  test('only a block over several days is multi-day', () {
    expect(_fullDay(12, 10).isMultiDay, isFalse);
    expect(_timed(12, 10, 9, 12).isMultiDay, isFalse);
    expect(_multiDay(12, 10, 2).isMultiDay, isTrue);
  });
}
