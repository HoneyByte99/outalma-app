import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import 'app_sheet.dart';

/// The one way the app confirms a step: a sheet that says what will happen,
/// one filled action and a way back. True once confirmed.
///
/// [destructive] fills the action in the error color (cancel, reject). With
/// [reason], the sheet adds an optional free-text field above the actions.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = false,
  TextEditingController? reason,
  String? reasonHint,
  Key? confirmKey,
}) async {
  final confirmed = await showAppSheet<bool>(
    context: context,
    isScrollControlled: reason != null,
    builder: (_) => ConfirmSheet(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
      reason: reason,
      reasonHint: reasonHint,
      confirmKey: confirmKey,
    ),
  );
  return confirmed == true;
}

class ConfirmSheet extends StatelessWidget {
  const ConfirmSheet({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    this.destructive = false,
    this.reason,
    this.reasonHint,
    this.confirmKey,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final TextEditingController? reason;
  final String? reasonHint;
  final Key? confirmKey;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: text.titleMedium?.copyWith(
              color: oc.primaryText,
              fontWeight: FontWeight.w700,
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    message,
                    style: text.bodyMedium?.copyWith(
                      color: oc.secondaryText,
                      height: 1.45,
                    ),
                  ),
                  if (reason != null) ...[
                    const SizedBox(height: 16),
                    TextField(
                      key: const Key('confirm-sheet-reason'),
                      controller: reason,
                      maxLines: 3,
                      maxLength: 500,
                      decoration: InputDecoration(hintText: reasonHint),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            key: confirmKey ?? const Key('confirm-sheet-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            style: destructive
                ? ElevatedButton.styleFrom(
                    backgroundColor: oc.error,
                    foregroundColor: oc.onFill,
                  )
                : null,
            child: Text(confirmLabel),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('confirm-sheet-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancelLabel),
          ),
        ],
      ),
    );
  }
}
