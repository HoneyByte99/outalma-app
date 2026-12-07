import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../domain/models/service.dart';

extension ServiceTitle on AsyncValue<Service?> {
  /// The listing's title, or a word that it is gone once the read says so.
  String titleOr(AppLocalizations l10n) => switch (this) {
    AsyncData(value: final Service s) => s.title,
    AsyncData() => l10n.serviceRemovedTitle,
    _ => valueOrNull?.title ?? '---',
  };

  /// Same, but nothing while the read is still pending.
  String? titleOrNull(AppLocalizations l10n) => hasValue ? titleOr(l10n) : null;
}
