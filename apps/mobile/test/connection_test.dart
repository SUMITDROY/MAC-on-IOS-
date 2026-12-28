import 'dart:async';
import 'dart:io';
import 'package:bridge/connection_error.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String local(Object e) => connectionError(e, negotiated: false, local: true);
  test('distinguishes blocked LAN from untrusted certificate', () {
    expect(
      local(const SocketException('private', osError: OSError('network', 65))),
      contains('Local Network'),
    );
    expect(local(const HandshakeException('private')), contains('certificate'));
    expect(local(TimeoutException('private')), isNot(contains('certificate')));
  });
  test('refused connections and negotiation errors omit sensitive details', () {
    final e = const SocketException('secret', osError: OSError('private', 61));
    expect(local(e), contains('refused'));
    expect(local(e), isNot(contains('secret')));
    expect(
      connectionError(e, negotiated: true, local: true),
      contains('negotiate'),
    );
  });
}
