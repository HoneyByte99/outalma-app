/// Appointment times are those of the service location, always in Senegal:
/// Africa/Dakar, UTC+0 all year, no daylight saving. Event times (messages,
/// timeline, notifications) stay in the device's zone instead.
library;

/// Offset of the service location's clock from UTC.
const Duration serviceTimeOffset = Duration.zero;

/// The wall clock at the service location for [instant], as a UTC-flagged
/// DateTime: format or compare its fields, never treat it as the instant.
DateTime toServiceTime(DateTime instant) =>
    instant.toUtc().add(serviceTimeOffset);

/// The instant at which the service location's clock reads the given time.
DateTime serviceInstant(
  int year,
  int month,
  int day, [
  int hour = 0,
  int minute = 0,
]) => DateTime.utc(year, month, day, hour, minute).subtract(serviceTimeOffset);

/// The service location's wall clock now.
DateTime serviceNow([DateTime? now]) => toServiceTime(now ?? DateTime.now());

/// Whether [instant] falls on the calendar day of [day] (its year, month and
/// day fields only) at the service location.
bool isOnServiceDay(DateTime instant, DateTime day) {
  final t = toServiceTime(instant);
  return t.year == day.year && t.month == day.month && t.day == day.day;
}
