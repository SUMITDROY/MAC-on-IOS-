import 'dart:async';
import 'dart:io';

String connectionError(
  Object failure, {
  required bool negotiated,
  required bool local,
}) {
  if (negotiated) {
    return 'Unable to negotiate video. Create a fresh invitation and retry.';
  }
  if (failure is TlsException) {
    return 'Unable to verify the Mac certificate. Scan a new QR code directly from Bridge on your Mac.';
  }
  if (failure is WebSocketException || failure is HttpException) {
    return 'Unable to join this invitation. Create a new one on the Mac and scan it once.';
  }
  if (failure is SocketException) {
    final code = failure.osError?.errorCode;
    if (code == 61 || code == 111) {
      return 'Unable to connect. The Mac refused the connection. Create a fresh Wi-Fi invitation.';
    }
    if (local && [1, 13, 51, 64, 65, 101, 113].contains(code)) {
      return 'Unable to reach the Mac (network $code). Allow Local Network for Bridge in Settings and connect both devices to the same Wi-Fi.';
    }
  }
  if (failure is TimeoutException || failure is SocketException) {
    return local
        ? 'Unable to reach the Mac. Check Local Network access, use the same Wi-Fi and avoid guest network isolation.'
        : 'Unable to reach the signalling server. Check its address and network.';
  }
  return 'Unable to start the session. Reopen Bridge and try again.';
}
