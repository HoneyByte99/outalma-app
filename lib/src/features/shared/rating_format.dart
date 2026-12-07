import 'package:intl/intl.dart';

/// A rating out of 5 with one decimal, in the app language ("4,5" in French).
String formatRating(double average, String locale) =>
    NumberFormat('0.0', locale).format(average);
