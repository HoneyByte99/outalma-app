/// The provider may start a service from one hour before its appointment, as
/// markInProgress enforces on the server (START_WINDOW_MS).
const Duration kStartWindow = Duration(hours: 1);

/// When the provider may start a service booked at [scheduledAt]; null when
/// the booking has no appointment, which can start at any time.
DateTime? startOpensAt(DateTime? scheduledAt) =>
    scheduledAt?.subtract(kStartWindow);

/// Whether a service booked at [scheduledAt] may start at [now].
bool canStartService(DateTime? scheduledAt, DateTime now) {
  final opens = startOpensAt(scheduledAt);
  return opens == null || !now.isBefore(opens);
}
