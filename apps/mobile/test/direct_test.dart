import 'package:bridge/direct.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('direct invitations require one offer and reject injected filters', () {
    const id = '12345678-1234-1234-1234-123456789abc';
    const row = {'id': id, 'offer': 'v=0\r\n'};
    expect(DirectOffer.parse([row]).id, id);
    for (final bad in [
      [],
      [row, row],
      [
        {...row, 'id': '$id&select=*'},
      ],
      [
        {...row, 'offer': 'invalid'},
      ],
    ]) {
      expect(() => DirectOffer.parse(bad), throwsA(isA<DirectFailure>()));
    }
  });
}
