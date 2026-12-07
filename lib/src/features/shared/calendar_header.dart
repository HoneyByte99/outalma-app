import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_theme.dart';

/// Header of every calendar: the month on the left with its arrows, the view on the right.
///
/// Replaces table_calendar's own header, whose format button names the view
/// it switches to rather than the one on screen.
class AppCalendarHeader extends StatelessWidget {
  const AppCalendarHeader({
    super.key,
    required this.focusedDay,
    required this.format,
    required this.onFormatChanged,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime focusedDay;
  final CalendarFormat format;
  final ValueChanged<CalendarFormat> onFormatChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final month = DateFormat.yMMMM(locale).format(focusedDay);
    final title = month.isEmpty
        ? month
        : month[0].toUpperCase() + month.substring(1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          // The arrows keep their place whatever the month name's length.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                title,
                maxLines: 1,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          _Arrow(
            icon: Icons.chevron_left_rounded,
            label: l10n.calendarPreviousPeriod,
            onTap: onPrevious,
          ),
          _Arrow(
            icon: Icons.chevron_right_rounded,
            label: l10n.calendarNextPeriod,
            onTap: onNext,
          ),
          const SizedBox(width: 6),
          CalendarFormatSwitch(format: format, onChanged: onFormatChanged),
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 34,
          height: 44,
          child: Icon(icon, size: 26, color: context.oc.primary),
        ),
      ),
    );
  }
}

/// Two-week or month view, as a segmented control: the highlighted option is the view on screen.
class CalendarFormatSwitch extends StatelessWidget {
  const CalendarFormatSwitch({
    super.key,
    required this.format,
    required this.onChanged,
  });

  final CalendarFormat format;
  final ValueChanged<CalendarFormat> onChanged;

  static const formats = [CalendarFormat.twoWeeks, CalendarFormat.month];
  static const double _height = 32;
  static const double _inset = 2;
  static const double _padding = 12;
  static const _duration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final labels = [l10n.calendarFormatTwoWeeks, l10n.calendarFormatMonth];
    final style = Theme.of(context).textTheme.titleSmall!.copyWith(height: 1.2);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final widths = [
      for (final label in labels)
        _textWidth(label, style, scaler, Directionality.of(context)) +
            2 * _padding,
    ];
    final index = format == CalendarFormat.month ? 1 : 0;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Container(
        height: _height,
        padding: const EdgeInsets.all(_inset),
        decoration: BoxDecoration(
          color: oc.primaryText.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(_height / 2),
        ),
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: _duration,
              curve: Curves.easeOutCubic,
              left: index == 0 ? 0 : widths[0],
              width: widths[index],
              top: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: oc.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(_height / 2 - _inset),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < formats.length; i++)
                  Semantics(
                    container: true,
                    button: true,
                    selected: i == index,
                    inMutuallyExclusiveGroup: true,
                    child: GestureDetector(
                      key: ValueKey('calendar-format-${formats[i].name}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: i == index ? null : () => onChanged(formats[i]),
                      child: SizedBox(
                        width: widths[i],
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: _duration,
                            style: style.copyWith(
                              color: i == index ? oc.primary : oc.secondaryText,
                            ),
                            child: Text(labels[i], maxLines: 1),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static double _textWidth(
    String text,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}
