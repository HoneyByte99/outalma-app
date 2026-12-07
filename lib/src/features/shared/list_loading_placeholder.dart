import 'package:material_ui/material_ui.dart';

import '../../app/app_spacing.dart';
import '../../app/app_theme.dart';

/// The loading state of a card list: a few card-shaped blocks where the cards
/// will land, the same on every list screen.
class ListLoadingPlaceholder extends StatelessWidget {
  const ListLoadingPlaceholder({super.key, this.count = 4, this.height = 90});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.l,
        AppSpacing.l,
        AppSpacing.l,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        height: height,
        decoration: BoxDecoration(
          color: oc.border,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
        ),
      ),
    );
  }
}
