// Regression 2026-12-06: in dark mode both calendars dimmed weekends and lit
// days of other months, from table_calendar's greys tuned for white.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/features/shared/app_calendar_style.dart';
import 'package:table_calendar/table_calendar.dart';

Future<(CalendarStyle, DaysOfWeekStyle, BuildContext)> _styles(
  WidgetTester tester,
  ThemeData theme,
) async {
  late CalendarStyle calendar;
  late DaysOfWeekStyle days;
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) {
          ctx = context;
          calendar = appCalendarStyle(context, markerColor: Colors.green);
          days = appDaysOfWeekStyle(context);
          return const SizedBox();
        },
      ),
    ),
  );
  return (calendar, days, ctx);
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('$name: weekends read like weekdays, other months recede', (
      tester,
    ) async {
      final (calendar, days, ctx) = await _styles(tester, theme());
      final oc = ctx.oc;
      expect(calendar.weekendTextStyle.color, oc.primaryText);
      expect(calendar.defaultTextStyle.color, oc.primaryText);
      final outside = calendar.outsideTextStyle.color!;
      final surface = oc.background;
      expect(
        _contrast(outside, surface),
        lessThan(_contrast(oc.primaryText, surface)),
      );
      expect(days.weekendStyle.color, days.weekdayStyle.color);
    });

    testWidgets('$name: the selected day stays legible on its circle', (
      tester,
    ) async {
      final (calendar, _, ctx) = await _styles(tester, theme());
      final circle = (calendar.selectedDecoration as BoxDecoration).color!;
      expect(
        _contrast(calendar.selectedTextStyle.color!, circle),
        greaterThanOrEqualTo(4.5),
      );
      expect(circle, ctx.oc.primary);
    });
  }
}
