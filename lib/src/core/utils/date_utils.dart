import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';

// Formatters for event times (messages, timeline, notifications), shown in the
// device's zone and in the app language. Appointment times go through
// schedule_label.dart instead.

/// Relative time in the app language: now, minutes, hours, yesterday, the
/// weekday within a week, then a short date.
String formatRelativeTime(DateTime dt, AppLocalizations l10n) {
  dt = dt.toLocal();
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return l10n.notificationTimeNow;
  if (diff.inMinutes < 60) return l10n.notificationTimeMinutes(diff.inMinutes);
  if (diff.inHours < 24) return l10n.notificationTimeHours(diff.inHours);
  if (diff.inDays == 1) return l10n.notificationTimeYesterday;
  if (diff.inDays < 7) return DateFormat('EEEE', l10n.localeName).format(dt);
  return DateFormat('d MMM', l10n.localeName).format(dt);
}

String formatAbsoluteDate(DateTime dt, String locale) =>
    DateFormat('d MMM yyyy', locale).format(dt.toLocal());

String formatAbsoluteDateTime(DateTime dt, String locale) =>
    DateFormat('d MMM yyyy, HH:mm', locale).format(dt.toLocal());

String formatTime(DateTime dt) => DateFormat('HH:mm').format(dt.toLocal());

/// Label for a chat day separator: "Today" / "Yesterday" (passed in,
/// localized by the caller) for recent days, the weekday name within the
/// last week, otherwise an absolute date.
String formatChatDaySeparator(
  DateTime dt, {
  required String today,
  required String yesterday,
  required String locale,
}) {
  dt = dt.toLocal();
  final now = DateTime.now();
  final day = DateTime(dt.year, dt.month, dt.day);
  final todayDay = DateTime(now.year, now.month, now.day);
  final diffDays = todayDay.difference(day).inDays;
  if (diffDays <= 0) return today;
  if (diffDays == 1) return yesterday;
  if (diffDays < 7) return DateFormat('EEEE', locale).format(dt);
  return DateFormat('d MMMM yyyy', locale).format(dt);
}

/// True when [a] and [b] fall on different calendar days on the device.
bool isDifferentDay(DateTime a, DateTime b) {
  a = a.toLocal();
  b = b.toLocal();
  return a.year != b.year || a.month != b.month || a.day != b.day;
}
