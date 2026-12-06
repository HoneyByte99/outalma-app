/// A time range during which the provider is unavailable.
///
/// The provider calendar writes every instant as a UTC wall clock: a full day
/// at 12:00 UTC, a multi-day block from 12:00 UTC on its first day to 23:59 UTC
/// on its last, and a timed block at its hours in UTC. Days and hours are
/// therefore read back in UTC, never in the device's zone.
class BlockedSlot {
  const BlockedSlot({
    required this.id,
    required this.date,
    this.endDate,
    this.reason,
  });

  final String id;

  /// Start of the blocked period.
  final DateTime date;

  /// End of the blocked period. If null, the entire day is blocked.
  final DateTime? endDate;

  /// Optional reason ("Congé", "RDV perso"...).
  final String? reason;

  /// Whether this slot blocks an entire day (no endDate).
  bool get isFullDay => endDate == null;

  /// First blocked calendar day, as a UTC midnight.
  DateTime get firstDay => _utcDay(date);

  /// Last blocked calendar day, as a UTC midnight.
  DateTime get lastDay => endDate == null ? firstDay : _utcDay(endDate!);

  /// Whether the block spans more than one calendar day.
  bool get isMultiDay => lastDay.isAfter(firstDay);

  /// Whether [day] (its year, month and day only) falls in the block.
  bool coversDay(DateTime day) {
    final d = DateTime.utc(day.year, day.month, day.day);
    return !d.isBefore(firstDay) && !d.isAfter(lastDay);
  }

  /// Whether a booking starting at the wall-clock time [start] is blocked.
  bool blocksStart(DateTime start) {
    if (!coversDay(start)) return false;
    if (isFullDay || isMultiDay) return true;
    final from = date.toUtc();
    final to = endDate!.toUtc();
    final m = start.hour * 60 + start.minute;
    return m >= from.hour * 60 + from.minute && m < to.hour * 60 + to.minute;
  }

  static DateTime _utcDay(DateTime t) {
    final u = t.toUtc();
    return DateTime.utc(u.year, u.month, u.day);
  }
}
