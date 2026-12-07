import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';

/// One choice of a [CapsuleSegments].
class CapsuleSegment {
  const CapsuleSegment({
    required this.label,
    this.icon,
    this.badge = 0,
    this.semanticLabel,
    this.key,
  });

  final String label;
  final IconData? icon;

  /// Unread count shown next to the label; nothing when zero.
  final int badge;

  /// What a screen reader says instead of the label, such as the unread count.
  final String? semanticLabel;
  final Key? key;
}

/// Height of the capsules of a page header (mode, place), centered in their touch target.
const double headerCapsuleHeight = 36;

/// The white glass of the native tab bar, as a capsule of [height].
BoxDecoration capsuleTrack(BuildContext context, double height) {
  final oc = context.oc;
  return BoxDecoration(
    color: oc.surface.withValues(alpha: 0.85),
    borderRadius: BorderRadius.circular(height / 2),
    border: Border.all(color: oc.border.withValues(alpha: 0.6), width: 0.5),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: context.isDark ? 0.3 : 0.05),
        blurRadius: 12,
        offset: const Offset(0, 2),
      ),
    ],
  );
}

/// The neutral lens the native tab bar slides under its selected tab.
BoxDecoration capsuleLens(BuildContext context, double height) => BoxDecoration(
  color: context.oc.primaryText.withValues(alpha: context.isDark ? 0.14 : 0.07),
  borderRadius: BorderRadius.circular(height / 2),
);

/// Segmented choice drawn like the selection of the native tab bar: a capsule track and a tinted capsule sliding under the choice.
class CapsuleSegments extends StatelessWidget {
  const CapsuleSegments({
    super.key,
    required this.segments,
    required this.position,
    required this.onSelect,
  });

  /// Selected index, fractional while a tab view is being swiped.
  final double position;
  final List<CapsuleSegment> segments;
  final ValueChanged<int> onSelect;

  static const double height = 40;
  static const double _inset = 3;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.titleSmall!.copyWith(height: 1.2, fontWeight: FontWeight.w600);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Container(
        height: height,
        padding: const EdgeInsets.all(_inset),
        decoration: capsuleTrack(context, height),
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth / segments.length;
            final at = position.clamp(0, segments.length - 1).toDouble();
            return Stack(
              children: [
                Positioned(
                  left: at * width,
                  width: width,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: capsuleLens(context, height - 2 * _inset),
                  ),
                ),
                Positioned.fill(
                  child: Row(
                    children: [
                      for (var i = 0; i < segments.length; i++)
                        Expanded(
                          child: _SegmentLabel(
                            segment: segments[i],
                            selected: (1 - (at - i).abs())
                                .clamp(0, 1)
                                .toDouble(),
                            style: style,
                            onTap: () => onSelect(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SegmentLabel extends StatelessWidget {
  const _SegmentLabel({
    required this.segment,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  final CapsuleSegment segment;

  /// 1 under the capsule, 0 away from it.
  final double selected;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final color = Color.lerp(oc.secondaryText, oc.primary, selected)!;
    final weight = FontWeight.lerp(FontWeight.w500, FontWeight.w600, selected);
    return Semantics(
      container: true,
      button: true,
      selected: selected > 0.5,
      inMutuallyExclusiveGroup: true,
      label: segment.semanticLabel,
      excludeSemantics: segment.semanticLabel != null,
      child: GestureDetector(
        key: segment.key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (segment.icon != null) ...[
                Icon(segment.icon, size: 17, color: color),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  segment.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(color: color, fontWeight: weight),
                ),
              ),
              if (segment.badge > 0) ...[
                const SizedBox(width: 6),
                _Count(segment.badge),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: oc.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        count > 9 ? '9+' : '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onPrimary,
        ),
      ),
    );
  }
}

/// [CapsuleSegments] over a [TabController]: the capsule follows the finger while the tab view is swiped.
class CapsuleTabBar extends StatelessWidget implements PreferredSizeWidget {
  const CapsuleTabBar({
    super.key,
    required this.controller,
    required this.segments,
  });

  final TabController controller;
  final List<CapsuleSegment> segments;

  static const _padding = EdgeInsets.fromLTRB(16, 4, 16, 8);

  @override
  Size get preferredSize =>
      Size.fromHeight(CapsuleSegments.height + _padding.vertical);

  @override
  Widget build(BuildContext context) {
    final animation = controller.animation!;
    return Padding(
      padding: _padding,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) => CapsuleSegments(
          segments: segments,
          position: animation.value,
          onSelect: controller.animateTo,
        ),
      ),
    );
  }
}

/// [CapsuleSegments] for a plain value: the capsule slides to the new choice.
class CapsuleChoice<T> extends StatelessWidget {
  const CapsuleChoice({
    super.key,
    required this.values,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<T> values;
  final List<CapsuleSegment> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final index = values.indexOf(selected).toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween(end: index),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, at, _) => CapsuleSegments(
        segments: segments,
        position: at,
        onSelect: (i) {
          if (values[i] != selected) onChanged(values[i]);
        },
      ),
    );
  }
}
