import 'package:intl/intl.dart';

import '../../domain/booking/service_time.dart';

/// The appointment at the service location's clock, with that clock named.
String formatSchedule(DateTime instant, String locale, String zoneHint) {
  final dt = toServiceTime(instant);
  final dateFmt = DateFormat('EEE d MMMM yyyy', locale);
  final timeFmt = DateFormat('HH:mm', locale);
  return '${dateFmt.format(dt)} à ${timeFmt.format(dt)} ($zoneHint)';
}

/// Short form for a header line, still at the service location's clock.
String formatScheduleShort(DateTime instant, String locale) {
  final dt = toServiceTime(instant);
  return '${DateFormat('EEE d MMM', locale).format(dt)}, '
      '${DateFormat('HH:mm', locale).format(dt)}';
}
