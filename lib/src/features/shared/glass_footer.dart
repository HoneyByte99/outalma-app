import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';

/// Bottom action area of a page: the content shows through a blurred veil,
/// like the system glass bars, and the safe area stays clear. The page sets
/// extendBody so its content can run under it.
class GlassFooter extends StatelessWidget {
  const GlassFooter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: ColoredBox(
          color: oc.background.withValues(alpha: 0.78),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + bottom),
            child: child,
          ),
        ),
      ),
    );
  }
}
