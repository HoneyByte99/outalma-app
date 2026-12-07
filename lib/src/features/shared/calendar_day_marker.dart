import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_theme.dart';

/// What sits under a calendar day: how many bookings it holds, and whether it is blocked.
///
/// Returned by a TableCalendar markerBuilder, it lands at the bottom of the
/// cell, below the day circle (see appCalendarStyle).
class CalendarDayMarker extends StatelessWidget {
  const CalendarDayMarker({
    super.key,
    required this.count,
    this.blocked = false,
    this.muted = false,
  });

  final int count;
  final bool blocked;

  /// A day of another month, dimmed like its number.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    if (count <= 0 && !blocked) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Opacity(
        opacity: muted ? 0.45 : 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (count > 0) CalendarCountBadge(count: count),
            if (count > 0 && blocked) const SizedBox(width: 3),
            if (blocked) const CalendarBlockedMark(),
          ],
        ),
      ),
    );
  }
}

/// A day's booking count: a small tinted pill, never a control.
class CalendarCountBadge extends StatelessWidget {
  const CalendarCountBadge({super.key, required this.count});

  final int count;

  static const double height = 15;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: l10n.calendarDayBookings(count),
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Container(
          height: height,
          constraints: const BoxConstraints(minWidth: height),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            // Lighter in light mode so the teal number keeps a 4.5 contrast.
            color: oc.primary.withValues(alpha: dark ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: Text(
            count > 9 ? '9+' : '$count',
            style: TextStyle(
              color: oc.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

/// A blocked day: the same sign as the Block action, in the error color, with no number.
class CalendarBlockedMark extends StatelessWidget {
  const CalendarBlockedMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context)!.calendarLegendBlocked,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: CalendarCountBadge.height,
        child: Icon(Icons.block_rounded, size: 13, color: context.oc.error),
      ),
    );
  }
}
