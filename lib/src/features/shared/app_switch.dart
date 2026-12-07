import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';

/// The one switch of the app: native on iOS, in the brand color, like the tab bar's tint.
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Switch.adaptive(
      value: value,
      onChanged: onChanged,
      activeTrackColor: oc.primary,
      activeThumbColor: Theme.of(context).colorScheme.onPrimary,
    );
  }
}
