import 'package:bridge/protocol.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:ui';

void main() {
  test('letterbox and pillarbox', () {
    expect(
      normalize(const Offset(50, 50), const Size(100, 100), 2),
      const Offset(.5, .5),
    );
    expect(normalize(const Offset(50, 24), const Size(100, 100), 2), isNull);
    expect(normalize(const Offset(24, 50), const Size(100, 100), .5), isNull);
    expect(
      normalize(const Offset(75, 100), const Size(100, 100), .5),
      const Offset(1, 1),
    );
  });
  test('reject insecure and malformed invitations', () {
    final path = '/v1/${"a" * 32}';
    expect(invitation('ws://host$path'), isNull);
    expect(invitation('wss://host$path'), isNotNull);
    expect(invitation('wss://host$path?x'), isNull);
    final local = 'wss://127.0.0.1:43210$path';
    expect(invitation('$local#sha256=${"a" * 64}'), isNotNull);
    expect(invitation('$local#sha256=bad'), isNull);
    expect(invitation('$local#other=${"a" * 64}'), isNull);
  });
  test(
    'transcript vector',
    () => expect(verification('a', 'bc'), 'ba7816bf8f'),
  );
}
