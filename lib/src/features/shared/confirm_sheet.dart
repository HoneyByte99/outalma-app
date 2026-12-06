import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import 'app_sheet.dart';

/// The text field of a [showTextSheet]: a free reason, or a name to give.
class SheetField {
  const SheetField({
    this.hint,
    this.maxLines = 3,
    this.maxLength = 500,
    this.autofocus = false,
    this.required = false,
  });

  final String? hint;
  final int maxLines;
  final int? maxLength;
  final bool autofocus;

  /// The action stays disabled while the field is blank.
  final bool required;
}

/// The one way the app asks before acting: a sheet that says what will
/// happen, one filled action and a way back. True once confirmed.
///
/// [destructive] fills the action in the error color (cancel, delete, sign
/// out). [detail] goes under the message. With no [cancelLabel] the sheet
/// only informs, and its action closes it.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = false,
  Widget? detail,
  Key? confirmKey,
}) async {
  final result = await showAppSheet<Object>(
    context: context,
    builder: (_) => ConfirmSheet(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
      detail: detail,
      confirmKey: confirmKey,
    ),
  );
  return result == true;
}

/// [showConfirmSheet] with a text field: the trimmed text once confirmed,
/// null when the user backs out. The sheet owns the field's controller.
Future<String?> showTextSheet(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  required String cancelLabel,
  required SheetField field,
  bool destructive = false,
  Key? confirmKey,
}) async {
  final result = await showAppSheet<Object>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ConfirmSheet(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
      field: field,
      confirmKey: confirmKey,
    ),
  );
  return result is String ? result : null;
}

class ConfirmSheet extends StatefulWidget {
  const ConfirmSheet({
    super.key,
    required this.title,
    this.message,
    required this.confirmLabel,
    this.cancelLabel,
    this.destructive = false,
    this.field,
    this.detail,
    this.confirmKey,
  });

  final String title;
  final String? message;
  final String confirmLabel;
  final String? cancelLabel;
  final bool destructive;
  final SheetField? field;
  final Widget? detail;
  final Key? confirmKey;

  @override
  State<ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<ConfirmSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _ready {
    final f = widget.field;
    return f == null || !f.required || _controller.text.trim().isNotEmpty;
  }

  void _confirm() {
    if (!_ready) return;
    Navigator.of(
      context,
    ).pop(widget.field == null ? true : _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final text = Theme.of(context).textTheme;
    final f = widget.field;

    Widget action() => ElevatedButton(
      key: widget.confirmKey ?? const Key('confirm-sheet-confirm'),
      onPressed: _ready ? _confirm : null,
      style: widget.destructive
          ? ElevatedButton.styleFrom(
              backgroundColor: oc.error,
              foregroundColor: oc.onFill,
            )
          : null,
      child: Text(widget.confirmLabel),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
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
                  if (widget.message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      widget.message!,
                      style: text.bodyMedium?.copyWith(
                        color: oc.secondaryText,
                        height: 1.45,
                      ),
                    ),
                  ],
                  if (widget.detail != null) ...[
                    const SizedBox(height: 12),
                    widget.detail!,
                  ],
                  if (f != null) ...[
                    const SizedBox(height: 16),
                    TextField(
                      key: const Key('confirm-sheet-field'),
                      controller: _controller,
                      autofocus: f.autofocus,
                      maxLines: f.maxLines,
                      maxLength: f.maxLength,
                      textInputAction: f.maxLines == 1
                          ? TextInputAction.done
                          : TextInputAction.newline,
                      onSubmitted: f.maxLines == 1 ? (_) => _confirm() : null,
                      decoration: InputDecoration(hintText: f.hint),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // A required field enables the action as soon as it holds text.
          if (f != null)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (_, _, _) => action(),
            )
          else
            action(),
          if (widget.cancelLabel != null) ...[
            const SizedBox(height: 8),
            TextButton(
              key: const Key('confirm-sheet-cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(widget.cancelLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
