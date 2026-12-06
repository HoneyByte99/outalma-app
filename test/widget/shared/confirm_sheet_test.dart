import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/features/shared/confirm_sheet.dart';

/// Pumps a page whose button opens the sheet, then opens it.
Future<void> _open(WidgetTester tester, {bool destructive = false}) async {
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
    expect(find.byKey(const Key('confirm-sheet-field')), findsNothing);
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

  Future<void> openText(WidgetTester tester, {bool required = false}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTextSheet(
              context,
              title: 'Nommer cette adresse',
              confirmLabel: 'Enregistrer',
              cancelLabel: 'Annuler',
              field: SheetField(
                hint: 'Maison',
                maxLines: 1,
                required: required,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('a text sheet returns the trimmed text, null on back', (
    tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showTextSheet(
              context,
              title: 'Motif',
              confirmLabel: 'Oui, annuler',
              cancelLabel: 'Retour',
              field: const SheetField(hint: 'Motif (facultatif)'),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('confirm-sheet-field')),
      '  Empêchement  ',
    );
    await tester.tap(find.text('Oui, annuler'));
    await tester.pumpAndSettle();
    expect(result, 'Empêchement');

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // An optional field confirms empty.
    await tester.tap(find.text('Oui, annuler'));
    await tester.pumpAndSettle();
    expect(result, '');

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('a required field keeps the action off until it holds text', (
    tester,
  ) async {
    await openText(tester, required: true);
    ElevatedButton action() => tester.widget<ElevatedButton>(
      find.byKey(const Key('confirm-sheet-confirm')),
    );
    expect(action().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('confirm-sheet-field')), '   ');
    await tester.pump();
    expect(action().onPressed, isNull);
    await tester.enterText(
      find.byKey(const Key('confirm-sheet-field')),
      'Maison',
    );
    await tester.pump();
    expect(action().onPressed, isNotNull);
  });

  testWidgets('without a way back the sheet only informs', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showConfirmSheet(
              context,
              title: 'Besoin d\'aide ?',
              detail: const SelectableText('Référence : abc123'),
              confirmLabel: 'Terminé',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Référence : abc123'), findsOneWidget);
    expect(find.byKey(const Key('confirm-sheet-cancel')), findsNothing);
    await tester.tap(find.text('Terminé'));
    await tester.pumpAndSettle();
    expect(find.text('Référence : abc123'), findsNothing);
  });
}
