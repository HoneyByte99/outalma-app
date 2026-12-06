import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/features/shared/soft_top_edge.dart';

ScrollMetrics _at(double pixels) => FixedScrollMetrics(
  minScrollExtent: 0,
  maxScrollExtent: 1000,
  pixels: pixels,
  viewportDimension: 600,
  axisDirection: AxisDirection.down,
  devicePixelRatio: 1,
);

void main() {
  group('softTopEdgeStrength', () {
    test('is off at rest, so a list that has not moved stays crisp', () {
      expect(softTopEdgeStrength(_at(0), 24), 0);
    });

    test('comes in over the fade depth, then stays full', () {
      expect(softTopEdgeStrength(_at(12), 24), 0.5);
      expect(softTopEdgeStrength(_at(400), 24), 1);
    });

    test('ignores the overscroll above the top', () {
      expect(softTopEdgeStrength(_at(-40), 24), 0);
    });
  });

  testWidgets('scrolling under the header keeps the list where it is', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SoftTopEdge(
          child: ListView(
            controller: controller,
            children: [
              for (var i = 0; i < 40; i++)
                SizedBox(height: 60, child: Text('item $i')),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(ShaderMask), findsOneWidget);

    await tester.drag(find.text('item 3'), const Offset(0, -300));
    await tester.pumpAndSettle();
    final offset = controller.offset;
    expect(offset, greaterThan(24));

    // The fade came in with a rebuild; the list did not jump back.
    await tester.pump();
    expect(controller.offset, offset);
    expect(find.byType(ShaderMask), findsOneWidget);
  });
}
