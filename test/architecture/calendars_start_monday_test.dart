import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Weeks start on Monday in France and Senegal; the package defaults to Sunday.
void main() {
  test('every TableCalendar starts the week on Monday', () {
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      final calendars = 'TableCalendar<'.allMatches(source).length;
      final mondays = 'StartingDayOfWeek.monday'.allMatches(source).length;
      if (mondays < calendars) offenders.add(file.path);
    }
    expect(offenders, isEmpty);
  });
}
