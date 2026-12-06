import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:material_ui/material_ui.dart';

/// Folds part of a tab's pinned header while the content scrolls down and
/// brings it back on scroll up, as the native tab bar does. Wraps a
/// NestedScrollView, which takes [ScrollFoldState.outer] as its controller.
class ScrollFold extends StatefulWidget {
  const ScrollFold({super.key, required this.builder, this.holdOpen});

  /// While this has focus the folding part stays open, such as a search being typed.
  final FocusNode? holdOpen;

  final Widget Function(BuildContext context, ScrollFoldState fold) builder;

  @override
  State<ScrollFold> createState() => ScrollFoldState();
}

class ScrollFoldState extends State<ScrollFold>
    with SingleTickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );

  /// Controller of the outer scroll view, the NestedScrollView itself.
  final outer = ScrollController();

  /// How open the folding part is, from 0 to 1.
  double get reveal => Curves.easeOut.transform(_open.value);

  @override
  void initState() {
    super.initState();
    widget.holdOpen?.addListener(_keepOpenWhileFocused);
    _open.addStatusListener(_settle);
  }

  @override
  void didUpdateWidget(ScrollFold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holdOpen == widget.holdOpen) return;
    oldWidget.holdOpen?.removeListener(_keepOpenWhileFocused);
    widget.holdOpen?.addListener(_keepOpenWhileFocused);
  }

  @override
  void dispose() {
    widget.holdOpen?.removeListener(_keepOpenWhileFocused);
    _open.dispose();
    outer.dispose();
    super.dispose();
  }

  void _keepOpenWhileFocused() {
    if (widget.holdOpen?.hasFocus ?? false) _open.forward();
  }

  /// [cover] reads the scroll extent of the frame before: once more after the fold settles.
  void _settle(AnimationStatus status) {
    if (status.isAnimating) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// How much of the body the pinned header, [extent] tall, covers. Once
  /// folded the header covers it all; when the folding part comes back the
  /// body is pushed down instead.
  double cover(double extent) {
    if (!outer.hasClients) return extent;
    final p = outer.position;
    if (!p.hasContentDimensions) return extent;
    return (extent - (p.maxScrollExtent - p.pixels)).clamp(0.0, extent);
  }

  bool _onScroll(ScrollUpdateNotification n) {
    final delta = n.scrollDelta ?? 0;
    // Only the finger counts: a bounce back from the bottom must not open it.
    if (n.dragDetails == null ||
        delta == 0 ||
        n.metrics.axis != Axis.vertical ||
        n.metrics.outOfRange ||
        (widget.holdOpen?.hasFocus ?? false)) {
      return false;
    }
    // The body's list moves down only once the large header is folded.
    if (delta > 0 && n.depth > 0 && n.metrics.pixels > 0) {
      _open.reverse();
    } else if (delta < 0) {
      _open.forward();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: _onScroll,
      child: ListenableBuilder(
        listenable: Listenable.merge([_open, outer]),
        builder: (context, _) => widget.builder(context, this),
      ),
    );
  }
}

/// A header part shown at [reveal] of its height, sliding up out of sight as it folds.
class FoldedPreferredSize extends StatelessWidget
    implements PreferredSizeWidget {
  const FoldedPreferredSize({
    super.key,
    required this.reveal,
    required this.child,
  });

  final double reveal;
  final PreferredSizeWidget child;

  @override
  Size get preferredSize =>
      Size.fromHeight(child.preferredSize.height * reveal);

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: reveal,
        child: Opacity(opacity: reveal, child: child),
      ),
    );
  }
}
