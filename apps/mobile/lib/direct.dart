import 'dart:async';
import 'dart:convert';
import 'dart:io';

const directStun = 'stun:stun.kinesisvideo.ap-south-1.amazonaws.com:443';
final directEndpoint = Uri.https('mac-on-ios.backend.amplify.app', '/');

class DirectFailure implements Exception {
  final String message;
  const DirectFailure(this.message);
}

class DirectOffer {
  final String id;
  final String sdp;
  const DirectOffer(this.id, this.sdp);

  static DirectOffer parse(Object? rows) {
    if (rows case [{'id': final String id, 'offer': final String offer}]) {
      if (RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$').hasMatch(id) &&
          offer.startsWith('v=0') &&
          utf8.encode(offer).length <= 65536) {
        return DirectOffer(id, offer);
      }
    }
    throw const DirectFailure(
      'Start internet pairing on your Mac first, then retry.',
    );
  }
}

class DirectClient {
  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);
  final Map<String, String> _cookies = {};
  String _key = '', _token = '';
  void close() {
    _http.close(force: true);
    _cookies.clear();
    _token = '';
  }

  Future<Object?> _call(
    String path, {
    String method = 'GET',
    Map<String, String>? body,
  }) async {
    final uri = path.isEmpty
        ? Uri.https('mac-on-ios.amplify.app', '/client.json')
        : directEndpoint.resolve(path);
    if (path.isNotEmpty && uri.origin != directEndpoint.origin) {
      throw const FormatException();
    }
    final req = await _http.openUrl(method, uri);
    req.followRedirects = false;
    if (path.isNotEmpty) {
      req.headers.set('apikey', _key);
      if (_token.isNotEmpty) req.headers.set('Authorization', 'Bearer $_token');
      if (path.startsWith('/auth/') && _cookies.isNotEmpty) {
        req.headers.set(
          'cookie',
          _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
        );
      }
    }
    if (body != null) writeDirectBody(req, body);
    final response = await req.close().timeout(const Duration(seconds: 12));
    if (path.startsWith('/auth/')) {
      for (final c in response.cookies) {
        _cookies[c.name] = c.value;
      }
    }
    final data = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw DirectFailure(
        path.startsWith('/auth/')
            ? 'Bridge sign-in failed. Check your account.'
            : 'Amplify request failed. Try again.',
      );
    }
    if (data.length > 200000) throw const FormatException();
    return data.isEmpty ? null : jsonDecode(data);
  }

  Future<Object?> _get(String path) async {
    for (var i = 0; ; i++) {
      try {
        return await _call(path);
      } catch (e) {
        if (i >= 2 || (e is! TimeoutException && e is! SocketException)) {
          rethrow;
        }
        await Future<void>.delayed(Duration(milliseconds: 400 << i));
      }
    }
  }

  Future<DirectOffer> login(
    String email,
    String password, {
    void Function(String)? progress,
  }) async {
    if (await _get('') case {'publishableKey': final String key}) {
      _key = key;
    } else {
      throw const FormatException();
    }
    await _call(
      '/auth/sign-in/email',
      method: 'POST',
      body: {'email': email, 'password': password},
    );
    if (await _get('/auth/token') case {'token': final String token}) {
      _token = token;
    } else {
      throw const DirectFailure('Bridge sign-in failed.');
    }
    progress?.call('Waiting for Mac…');
    return waitForOffer(
      () => _get('/rest/direct_invites?select=id,offer&answer=is.null'),
    );
  }

  Future<void> answer(DirectOffer offer, String sdp) async {
    final rows = await _call(
      '/rest/direct_invites?id=eq.${offer.id}&select=id',
      method: 'PATCH',
      body: {'answer': sdp},
    );
    if (rows is! List ||
        rows.length != 1 ||
        rows.first is! Map ||
        (rows.first as Map)['id'] != offer.id) {
      throw const DirectFailure(
        'The invitation expired or was used. Start again on your Mac.',
      );
    }
  }
}

// Dart freezes headers as soon as the first body bytes are written.
void writeDirectBody(HttpClientRequest request, Map<String, String> body) {
  final bytes = utf8.encode(jsonEncode(body));
  request.headers.contentType = ContentType.json;
  if (request.method == 'PATCH') {
    request.headers.set('Prefer', 'return=representation');
  }
  request.contentLength = bytes.length;
  request.add(bytes);
}

Future<DirectOffer> waitForOffer(
  Future<Object?> Function() read, {
  Duration interval = const Duration(seconds: 2),
}) async {
  for (var n = 0; n < 11; n++) {
    final rows = await read();
    if (rows is! List || rows.isNotEmpty || n == 10) {
      return DirectOffer.parse(rows);
    }
    await Future<void>.delayed(interval);
  }
  throw const DirectFailure('No active invitation on this account.');
}
