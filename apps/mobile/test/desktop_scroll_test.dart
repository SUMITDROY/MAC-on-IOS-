import 'package:bridge/desktop_scroll.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('landscape rail reaches both edges without host gestures', (
    tester,
  ) async {
    final controller = TransformationController();
    addTearDown(controller.dispose);
    var inputs = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: DesktopScroll(
          controller: controller,
          contentHeight: 1000,
          child: InteractiveViewer(
            constrained: false,
            transformationController: controller,
            panEnabled: false,
            scaleEnabled: false,
            child: GestureDetector(
              onPanUpdate: (_) => inputs++,
              child: const SizedBox(
                key: Key('desktop'),
                width: 800,
                height: 1000,
              ),
            ),
          ),
        ),
      ),
    );
    final desktop = find.byKey(const Key('desktop'));
    expect(tester.getTopLeft(desktop).dy, 0);
    await tester.dragFrom(const Offset(783, 50), const Offset(0, 440));
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(desktop).dy, 600);
    await tester.dragFrom(const Offset(783, 540), const Offset(0, -440));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(desktop).dy, 0);
    expect(inputs, 0);
  });
}
