import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_spacing.dart';
import '../../app/app_theme.dart';
import 'scroll_safe_center.dart';

/// The one empty and error state of every list screen: an icon, an optional
/// title, a message and an optional outlined action.
///
/// Presentational and stateless so callers own the copy and the action.
/// [EmptyStateView.error] is the load failure, with a retry, worded the same
/// on every screen.
///
/// Fills a bounded slot (an Expanded or a page body) and scrolls rather than
/// overflow when the keyboard squeezes it; [inline] drops that for a section
/// of a scrolling page.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    this.title,
    required this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.inline = false,
  }) : _isError = false;

  /// A load failure; [onRetry] null leaves the message alone.
  const EmptyStateView.error({
    super.key,
    VoidCallback? onRetry,
    this.inline = false,
  }) : icon = Icons.wifi_off_rounded,
       title = null,
       message = '',
       actionLabel = null,
       actionIcon = Icons.refresh_rounded,
       onAction = onRetry,
       _isError = true;

  final IconData icon;
  final String? title;
  final String message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  /// In a scrolling column (a page section) instead of filling a slot.
  final bool inline;
  final bool _isError;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    final heading = _isError ? l10n.errorLoading : title;
    final body = _isError ? l10n.inboxLoadError : message;
    final label = _isError ? l10n.retry : actionLabel;
    // Centered while it fits, scrollable when the keyboard squeezes the slot
    // (otherwise the recovery button would be painted off-screen).
    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.xxxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: oc.icons),
          const SizedBox(height: AppSpacing.l),
          if (heading != null) ...[
            Text(
              heading,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.s),
          ],
          Text(
            body,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: oc.secondaryText),
          ),
          if (label != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.l),
            actionIcon == null
                ? OutlinedButton(onPressed: onAction, child: Text(label))
                : OutlinedButton.icon(
                    onPressed: onAction,
                    icon: Icon(actionIcon, size: 18),
                    label: Text(label),
                  ),
          ],
        ],
      ),
    );
    return inline ? content : ScrollSafeCenter(child: content);
  }
}
