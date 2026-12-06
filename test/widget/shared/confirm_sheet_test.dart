import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/features/shared/confirm_sheet.dart';

/// Pumps a page whose button opens the sheet, then opens it.
Future<void> _open(
  WidgetTester tester, {
  bool destructive = false,
  TextEditingController? reason,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showConfirmSheet(
              context,
              title: 'Annuler la réservation ?',
              message: "L'autre partie sera prévenue.",
              confirmLabel: 'Oui, annuler',
              cancelLabel: 'Retour',
              destructive: destructive,
              reason: reason,
              reasonHint: 'Motif (facultatif)',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('confirm returns true, back returns false', (tester) async {
    await _open(tester);
    expect(find.text('Annuler la réservation ?'), findsOneWidget);
    expect(find.byKey(const Key('confirm-sheet-reason')), findsNothing);
    await tester.tap(find.text('Oui, annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Annuler la réservation ?'), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Annuler la réservation ?'), findsNothing);
  });

  testWidgets('the result reaches the caller', (tester) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showConfirmSheet(
              context,
              title: 't',
              message: 'm',
              confirmLabel: 'ok',
              cancelLabel: 'back',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ok'));
    await tester.pumpAndSettle();
    expect(result, isTrue);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('back'));
    await tester.pumpAndSettle();
    expect(result, isFalse);

    // Dismissed by tapping outside counts as no.
    result = null;
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('a destructive step fills its action in the error color', (
    tester,
  ) async {
    await _open(tester, destructive: true);
    final button = tester.widget<ElevatedButton>(
      find.byKey(const Key('confirm-sheet-confirm')),
    );
    expect(
      button.style?.backgroundColor?.resolve({}),
      OutalmaColors.light.error,
    );
  });

  testWidgets('the reason field writes into the given controller', (
    tester,
  ) async {
    final reason = TextEditingController();
    addTearDown(reason.dispose);
    await _open(tester, reason: reason);
    await tester.enterText(
      find.byKey(const Key('confirm-sheet-reason')),
      'Empêchement',
    );
    await tester.tap(find.text('Oui, annuler'));
    await tester.pumpAndSettle();
    expect(reason.text, 'Empêchement');
  });
}
