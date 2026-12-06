import 'package:material_ui/material_ui.dart';

/// The iOS 26 soft scroll edge: content fades out as it slides under the
/// header above it, instead of being cut by a hard line. The fade only
/// appears once the content has moved, so a list at rest stays crisp.
class SoftTopEdge extends StatefulWidget {
  const SoftTopEdge({
    super.key,
    required this.child,
    this.overlap = 0,
    this.height = 24,
  });

  final Widget child;

  /// How far the pinned header covers the top of [child]: in a
  /// NestedScrollView the body slides under it once the header has folded.
  final double overlap;

  /// Depth of the fade, and the scroll distance over which it comes in.
  final double height;

  @override
  State<SoftTopEdge> createState() => _SoftTopEdgeState();
}

/// How strong the fade is for a scroll position, from 0 at rest to 1.
double softTopEdgeStrength(ScrollMetrics m, double height) =>
    ((m.pixels - m.minScrollExtent) / height).clamp(0.0, 1.0);

class _SoftTopEdgeState extends State<SoftTopEdge> {
  double _strength = 0;

  bool _onMetrics(ScrollMetrics m) {
    if (m.axis != Axis.vertical) return false;
    final s = softTopEdgeStrength(m, widget.height);
    if ((s - _strength).abs() > 0.01) setState(() => _strength = s);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final child = NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _onMetrics(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _onMetrics(n.metrics),
        child: widget.child,
      ),
    );
    // Only the alpha counts. Always masked, opaque at rest: swapping the mask in and out would rebuild the list and lose its position.
    final height = widget.height;
    final overlap = widget.overlap;
    return ShaderMask(
      key: const ValueKey('soft-top-edge'),
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        double at(double y) => (y / bounds.height).clamp(0.0, 1.0);
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black,
            Colors.black,
            Colors.black.withValues(alpha: 1 - _strength),
            Colors.black,
          ],
          stops: [0, at(overlap), at(overlap), at(overlap + height)],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}
