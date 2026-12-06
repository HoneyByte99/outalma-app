import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// App strings plus the material_ui Material, Cupertino and widgets localizations.
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
