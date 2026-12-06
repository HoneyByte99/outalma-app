import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/app_theme.dart';
import 'scroll_fold.dart';

/// Header of a tab's root page, as on iOS 26: a large title on the page
/// background that folds into the bar while the content scrolls, so the
/// glass tab bar and the header speak the same language.
class LargeTitleSliverAppBar extends StatelessWidget {
  const LargeTitleSliverAppBar({
    super.key,
    required this.title,
    this.actions,
    this.bottom,
    this.bottomReveal = 1,
  });

  final String title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  /// How much of [bottom] shows, from 0 to 1: see ScrollFold.
  final double bottomReveal;

  static const double _toolbar = kToolbarHeight;

  /// Height of the folded header, status bar included: what covers the top of a NestedScrollView body.
  static double foldedHeight(BuildContext context, {double bottomHeight = 0}) =>
      MediaQuery.paddingOf(context).top + _toolbar + bottomHeight;
  // Material pads the title 28 above the bottom edge, and not at all above a tab bar.
  static const double _largeTitleRow = 68;
  static const double _largeTitleRowAboveTabs = 48;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final theme = Theme.of(context);
    final shownBottom = bottom == null || bottomReveal >= 1
        ? bottom
        : FoldedPreferredSize(reveal: bottomReveal, child: bottom!);
    final bottomHeight = shownBottom?.preferredSize.height ?? 0;
    final bar = theme.appBarTheme;
    // The theme's title style would win over the large one, so it moves to titleLarge, which the folded title reads.
    return Theme(
      data: theme.copyWith(
        appBarTheme: AppBarThemeData(
          backgroundColor: bar.backgroundColor,
          foregroundColor: bar.foregroundColor,
          elevation: bar.elevation,
          iconTheme: bar.iconTheme,
          actionsIconTheme: bar.actionsIconTheme,
          centerTitle: bar.centerTitle,
          systemOverlayStyle: bar.systemOverlayStyle,
        ),
        textTheme: theme.textTheme.copyWith(
          headlineMedium: GoogleFonts.inter(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: oc.primaryText,
          ),
          titleLarge: bar.titleTextStyle,
        ),
      ),
      child: SliverAppBar.large(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: actions,
        bottom: shownBottom,
        toolbarHeight: _toolbar,
        // Material counts the status bar and the tab bar in this one, not in expandedHeight.
        collapsedHeight: foldedHeight(context, bottomHeight: bottomHeight),
        expandedHeight:
            _toolbar +
            (bottom == null ? _largeTitleRow : _largeTitleRowAboveTabs) +
            bottomHeight,
        backgroundColor: oc.background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
      ),
    );
  }
}
