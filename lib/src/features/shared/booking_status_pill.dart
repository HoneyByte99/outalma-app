import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_theme.dart';
import '../../domain/enums/booking_status.dart';
import 'booking_status_label.dart';

/// The color a booking status wears everywhere it is shown.
Color bookingStatusColor(OutalmaColors oc, BookingStatus status) =>
    switch (status) {
      BookingStatus.requested => oc.warning,
      BookingStatus.accepted => oc.primary,
      BookingStatus.inProgress => oc.statusInProgress,
      BookingStatus.done => oc.success,
      BookingStatus.rejected ||
      BookingStatus.cancelled ||
      BookingStatus.unknown => oc.secondaryText,
    };

/// A booking status as a tinted pill without an outline (design-bar.md).
class BookingStatusPill extends StatelessWidget {
  const BookingStatusPill({super.key, required this.status, this.label});

  final BookingStatus status;

  /// Overrides the status name, for an expired request for instance.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final color = bookingStatusColor(oc, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label ?? status.labelOf(AppLocalizations.of(context)!),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
