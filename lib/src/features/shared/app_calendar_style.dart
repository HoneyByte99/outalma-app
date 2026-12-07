import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../app/app_theme.dart';

/// Height of a week row: the day circle on top, the day's mark under it.
const double appCalendarRowHeight = 60;

/// Day styles of every TableCalendar, from the theme: the package's own greys assume a light background.
///
/// The bottom cell margin leaves room under the day circle for its mark,
/// so a count never covers the day number, selected or not.
CalendarStyle appCalendarStyle(
  BuildContext context, {
  CalendarFormat format = CalendarFormat.month,
}) {
  final oc = context.oc;
  final day = TextStyle(color: oc.primaryText, fontSize: 16);
  final muted = TextStyle(
    color: oc.secondaryText.withValues(alpha: 0.55),
    fontSize: 16,
  );
  // Two weeks across a month change are one stretch: no day reads as outside.
  final outside = format == CalendarFormat.month ? muted : day;
  return CalendarStyle(
    cellMargin: const EdgeInsets.fromLTRB(6, 4, 6, 20),
    defaultTextStyle: day,
    weekendTextStyle: day,
    outsideTextStyle: outside,
    disabledTextStyle: muted,
    todayDecoration: BoxDecoration(
      color: oc.primary.withValues(alpha: 0.15),
      shape: BoxShape.circle,
    ),
    todayTextStyle: TextStyle(
      color: oc.primary,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
    selectedDecoration: BoxDecoration(
      color: oc.primary,
      shape: BoxShape.circle,
    ),
    selectedTextStyle: TextStyle(
      color: Theme.of(context).colorScheme.onPrimary,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
  );
}

/// Weekday labels of every TableCalendar, weekends included, in the theme's secondary text.
DaysOfWeekStyle appDaysOfWeekStyle(BuildContext context) {
  final label = TextStyle(
    color: context.oc.secondaryText,
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );
  return DaysOfWeekStyle(weekdayStyle: label, weekendStyle: label);
}
