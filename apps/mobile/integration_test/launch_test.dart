import 'package:bridge/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Invitation validation, connection failure and recovery', (
    tester,
  ) async {
    final timer = Stopwatch()..start();
    app.main();
    await tester.pumpAndSettle();
    expect(find.text('Bridge'), findsOneWidget);
    debugPrint('Home settled after main: ${timer.elapsedMilliseconds} ms');
    final field = find.byType(TextField);
    final connect = find.text('Connect');
    for (final text in [
      '',
      'ws://127.0.0.1/v1/${"a" * 32}',
      'wss://127.0.0.1/v1/invalid',
    ]) {
      await tester.enterText(field, text);
      await tester.tap(connect);
      await tester.pumpAndSettle();
      expect(find.text('Paste a valid Bridge invitation'), findsOneWidget);
    }
    await tester.enterText(field, 'wss://127.0.0.1:1/v1/${"a" * 32}');
    timer.reset();
    await tester.tap(connect);
    final failure = find.textContaining('Unable to');
    for (var i = 0; i < 160 && failure.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(failure, findsOneWidget);
    debugPrint('Loopback failure visible: ${timer.elapsedMilliseconds} ms');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(connect, findsOneWidget);
    expect(tester.widget<TextField>(field).controller?.text, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
