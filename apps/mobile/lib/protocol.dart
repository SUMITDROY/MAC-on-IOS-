import 'dart:convert';
import 'dart:ui';
import 'package:crypto/crypto.dart';

String verification(String offer, String answer) =>
    sha256.convert(utf8.encode(offer + answer)).toString().substring(0, 10);

Uri? invitation(String raw) {
  final u = Uri.tryParse(raw.trim());
  if (u == null ||
      u.scheme != 'wss' ||
      u.host.isEmpty ||
      u.userInfo.isNotEmpty ||
      u.hasQuery ||
      (u.hasFragment &&
          (!u.hasPort ||
              !RegExp(r'^sha256=[a-f0-9]{64}$').hasMatch(u.fragment))) ||
      !RegExp(r'^/v1/[a-f0-9]{32}$').hasMatch(u.path)) {
    return null;
  }
  return u;
}

Offset? normalize(Offset p, Size view, double aspect) {
  if (view.isEmpty || !aspect.isFinite || aspect <= 0) return null;
  final width = view.aspectRatio > aspect ? view.height * aspect : view.width;
  final height = width / aspect;
  final x = (p.dx - (view.width - width) / 2) / width;
  final y = (p.dy - (view.height - height) / 2) / height;
  return x >= 0 && x <= 1 && y >= 0 && y <= 1 ? Offset(x, y) : null;
}
