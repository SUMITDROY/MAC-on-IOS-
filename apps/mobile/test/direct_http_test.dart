import 'dart:convert';
import 'dart:io';
import 'package:bridge/direct.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final method in ['PATCH', 'POST']) {
    test(
      '$method sends complete JSON with headers set before writing',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final client = HttpClient()..findProxy = (_) => 'DIRECT';
        addTearDown(() async {
          client.close(force: true);
          await server.close(force: true);
        });
        final body = method == 'PATCH'
            ? {'answer': 'v=0\r\ns=Bridge ✓\r\n'}
            : {'email': 'test@example.invalid'};
        final received = server.first.then((req) async {
          final data = await utf8.decoder.bind(req).join();
          req.response.write('[{"id":"test"}]');
          await req.response.close();
          return (req.headers, data);
        });
        final request = await client.open(
          method,
          server.address.address,
          server.port,
          '/',
        );
        writeDirectBody(request, body);
        final response = await request.close().timeout(
          const Duration(seconds: 5),
        );
        await response.drain<void>();
        final (headers, data) = await received;
        expect(
          headers.value('prefer'),
          method == 'PATCH' ? 'return=representation' : isNull,
        );
        expect(headers.contentType?.mimeType, 'application/json');
        expect(jsonDecode(data), body);
        expect(headers.contentLength, utf8.encode(data).length);
      },
    );
  }
}
