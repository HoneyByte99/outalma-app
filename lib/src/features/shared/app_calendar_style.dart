import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../app/app_theme.dart';

/// Day styles of every TableCalendar, from the theme: the package's own greys assume a light background.
CalendarStyle appCalendarStyle(
  BuildContext context, {
  required Color markerColor,
}) {
  final oc = context.oc;
  final day = TextStyle(color: oc.primaryText, fontSize: 16);
  final muted = TextStyle(
    color: oc.secondaryText.withValues(alpha: 0.55),
    fontSize: 16,
  );
  return CalendarStyle(
    defaultTextStyle: day,
    weekendTextStyle: day,
    outsideTextStyle: muted,
    disabledTextStyle: muted,
    todayDecoration: BoxDecoration(
      color: oc.primary.withValues(alpha: 0.15),
      shape: BoxShape.circle,
    ),
    todayTextStyle: TextStyle(color: oc.primary, fontSize: 16),
    selectedDecoration: BoxDecoration(
      color: oc.primary,
      shape: BoxShape.circle,
    ),
    selectedTextStyle: TextStyle(
      color: Theme.of(context).colorScheme.onPrimary,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
    markerDecoration: BoxDecoration(color: markerColor, shape: BoxShape.circle),
    markerSize: 6,
    markersMaxCount: 3,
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
