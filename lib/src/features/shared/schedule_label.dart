import 'package:intl/intl.dart';

import '../../domain/booking/service_time.dart';

// The one way an appointment is written, at the service location's clock.

/// Full form, with that clock named: "lun. 7 décembre 2026, 10:00 (heure de Dakar)".
String formatSchedule(DateTime instant, String locale, String zoneHint) =>
    '${DateFormat('EEE d MMMM yyyy, HH:mm', locale).format(toServiceTime(instant))}'
    ' ($zoneHint)';

/// Short form for cards and header lines: "lun. 7 déc., 10:00".
String formatScheduleShort(DateTime instant, String locale) =>
    DateFormat('EEE d MMM, HH:mm', locale).format(toServiceTime(instant));
