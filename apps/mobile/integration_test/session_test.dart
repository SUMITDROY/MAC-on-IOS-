import 'dart:convert';
import 'dart:io';
import 'package:bridge/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';

class TestTrust extends HttpOverrides {
  final String der;
  final Uri endpoint;
  TestTrust(this.der, this.endpoint);
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.badCertificateCallback = (cert, host, port) =>
        host == '127.0.0.1' &&
        host == endpoint.host &&
        port == endpoint.port &&
        base64Encode(cert.der) == der;
    return client;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const cert = String.fromEnvironment('BRIDGE_TEST_CERT');
  testWidgets('Native video and controls over WSS', (t) async {
    HttpOverrides.global = TestTrust(
      cert,
      Uri.parse(const String.fromEnvironment('BRIDGE_TEST_URL')),
    );
    addTearDown(() {
      HttpOverrides.global = null;
    });
    app.main();
    await t.pumpAndSettle();
    await t.enterText(
      find.byType(TextField),
      const String.fromEnvironment('BRIDGE_TEST_URL'),
    );
    final timer = Stopwatch()..start();
    await t.tap(find.text('Connect'));
    Future<void> waitFor(Finder target) async {
      for (int i = 0; i < 200; i++) {
        await t.pump(const Duration(milliseconds: 100));
        if (target.evaluate().isNotEmpty) return;
        if (find.textContaining('Unable to connect').evaluate().isNotEmpty) {
          break;
        }
      }
      fail(
        'Missing $target. Visible: ${t.widgetList<Text>(find.byType(Text)).map((e) => e.data)}',
      );
    }

    await waitFor(find.textContaining('Match this code'));
    final code = t
        .widget<Text>(find.textContaining('Match this code'))
        .data!
        .split('\n')
        .last;
    debugPrint('Client code $code');
    await waitFor(find.byIcon(Icons.zoom_in));
    await waitFor(find.text('2560×1440'));
    debugPrint('Received 2560×1440 after ${timer.elapsedMilliseconds} ms');
    await t.tap(find.byIcon(Icons.zoom_in));
    await t.pumpAndSettle();
    final center = t.getCenter(find.byType(RTCVideoView));
    final a = await t.startGesture(center - const Offset(25, 0));
    final b = await t.startGesture(center + const Offset(25, 0));
    for (int i = 1; i <= 6; i++) {
      await a.moveBy(const Offset(-6, 0));
      await b.moveBy(const Offset(6, 0));
      await t.pump();
    }
    await a.up();
    await b.up();
    await t.pumpAndSettle();
    expect(
      t
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .transformationController!
          .value
          .getMaxScaleOnAxis(),
      greaterThan(1),
    );
    await t.tap(find.byIcon(Icons.fit_screen));
    await t.tap(find.byIcon(Icons.check_circle));
    await t.pumpAndSettle();

    final video = find.byType(RTCVideoView);
    await t.tap(video);
    await t.longPress(video);
    await t.drag(video, const Offset(60, 0));
    await t.tap(find.byIcon(Icons.keyboard));
    await t.pumpAndSettle();
    await t.tap(find.text('esc'));
    await waitFor(find.textContaining('ms RTT'));
    debugPrint(t.widget<Text>(find.textContaining('ms RTT')).data);
    debugPrint('Streaming test pattern');
    await t.pump(const Duration(seconds: 3));
    await t.enterText(find.byType(TextField), 'A🌍');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.byIcon(Icons.close));
    await t.pumpAndSettle();
    expect(find.text('Connect'), findsOneWidget);
  }, skip: cert.isEmpty);
}
