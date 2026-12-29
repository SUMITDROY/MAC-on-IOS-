import 'direct.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'protocol.dart';
import 'connection_error.dart';

class DesktopLink extends ChangeNotifier {
  static const playback = MethodChannel('dev.bridge/playback');
  bool phoneSound = false, startingSound = false, hasSound = false;
  Future<void> toggleSound() async {
    if (closed || startingSound || !hasSound) return;
    if (!phoneSound) {
      startingSound = true;
      if (await playback.invokeMethod<bool>('start') != true || closed) {
        startingSound = false;
        return;
      }
    }
    await send({'kind': phoneSound ? 'macSound' : 'phoneSound'});
  }

  String deviceStatus = "";
  String? ticket;
  DesktopLink({this.ticket});
  bool receivedTicket = false;
  Timer? _probe;
  void checkLiveness() {
    if (closed || ticket == null || !receivedTicket) return;
    _probe?.cancel();
    _probe = Timer(const Duration(seconds: 3), pause);
    if (ready) {
      _clock
        ..reset()
        ..start();
      unawaited(
        send({
          'kind': 'ping',
          'width': renderer.videoWidth,
          'height': renderer.videoHeight,
        }),
      );
    }
  }

  void pause() {
    if (closed || ticket == null) return;
    unawaited(_socket?.close(4000));
  }

  final renderer = RTCVideoRenderer();
  HttpClient? _client;
  WebSocket? _socket;
  RTCPeerConnection? _peer;
  RTCDataChannel? _channel, _pointer;
  Timer? _timer;
  final _clock = Stopwatch();
  bool closed = false, ready = false;
  String status = 'Contacting Mac', code = '';
  int? latency;
  late final Future<void> _initialized = renderer.initialize();
  Future<void> connect(Uri uri) async {
    try {
      await _initialized;
      if (closed) return;
      final client = HttpClient(
        context: uri.hasFragment
            ? SecurityContext(withTrustedRoots: false)
            : null,
      )..connectionTimeout = const Duration(seconds: 10);
      _client = client;
      if (uri.hasFragment) {
        client.findProxy = (_) => 'DIRECT';
        final expected = uri.fragment.substring('sha256='.length);
        client.badCertificateCallback = (cert, host, port) =>
            host == uri.host &&
            port == uri.port &&
            sha256.convert(cert.der).toString() == expected;
      }
      final ws =
          await WebSocket.connect(
            uri.removeFragment().toString(),
            customClient: client,
            headers: ticket == null ? null : {'X-Bridge-Resume': ticket!},
          ).timeout(
            const Duration(seconds: 12),
            onTimeout: () => throw TimeoutException('connection'),
          );
      if (closed) {
        await ws.close();
        return;
      }
      _socket = ws;
      if (const bool.fromEnvironment('BRIDGE_PROBE')) {
        debugPrint('BRIDGE_PROBE WSS established');
      }
      ws.pingInterval = const Duration(seconds: 10);
      await for (final raw in ws) {
        if (raw is! String || raw.length > 65536) {
          throw const FormatException();
        }
        final msg = jsonDecode(raw);
        if (msg case {'type': 'ticket', 'value': final String token}) {
          if (uri.hasFragment &&
              _peer != null &&
              RegExp(r'^[0-9a-f]{64}$').hasMatch(token)) {
            ticket = token;
            receivedTicket = true;
            if (!ready) {
              _probe = Timer(const Duration(seconds: 12), pause);
            }
          }
          continue;
        }
        if (_peer != null) throw const FormatException();
        if (msg case {'type': 'offer', 'sdp': final String sdp}) {
          await _answer(sdp);
        } else {
          throw const FormatException();
        }
      }
      if (ws.closeCode == 4001 || ws.closeCode == 1000) {
        ticket = null;
      }
    } catch (failure) {
      status = connectionError(
        failure,
        negotiated: _socket != null,
        local: uri.hasFragment,
      );
      if (const bool.fromEnvironment('BRIDGE_PROBE')) {
        final number = failure is SocketException
            ? failure.osError?.errorCode
            : null;
        debugPrint(
          'BRIDGE_PROBE ${failure.runtimeType} code=$number stage=${_socket == null ? "transport" : "negotiation"}',
        );
      }
    } finally {
      await end();
    }
  }

  Future<void> connectDirect(DirectClient client, DirectOffer offer) async {
    var sendingAnswer = false;
    try {
      await _initialized;
      if (closed) return;
      status = 'Finding network addresses…';
      notifyListeners();
      final sdp = await _answer(offer.sdp, internet: true);
      if (closed) return;
      status = 'Sending answer to the Mac…';
      notifyListeners();
      sendingAnswer = true;
      await client.answer(offer, sdp);
      sendingAnswer = false;
      if (closed) return;
      status = 'Match this code on your Mac before approving';
      notifyListeners();
      client.close();
      final deadline = DateTime.now().add(const Duration(seconds: 110));
      while (!closed) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!ready && DateTime.now().isAfter(deadline)) {
          status =
              'Unable to connect directly. Check Mac approval or try a different network. Paid relay is off.';
          break;
        }
        if (ready && _clock.isRunning && _clock.elapsed.inSeconds > 10) break;
      }
    } catch (failure) {
      status = failure is DirectFailure
          ? 'Unable to connect. ${failure.message}'
          : sendingAnswer
          ? 'Unable to send the answer to Amplify. Check your network and start pairing again.'
          : failure is TimeoutException
          ? 'Unable to gather network addresses in time. Try a different network.'
          : 'Unable to prepare the WebRTC answer. Start pairing again on your Mac.';
    } finally {
      client.close();
      await end();
    }
  }

  Future<String> _answer(String offer, {bool internet = false}) async {
    final pc = await createPeerConnection({
      'iceServers': [
        if (internet)
          {
            'urls': [directStun],
          },
      ],
      'sdpSemantics': 'unified-plan',
    });
    if (closed) {
      await pc.dispose();
      throw const FormatException();
    }
    _peer = pc;
    pc.onTrack = (e) {
      if (!closed && e.track.kind == 'video' && e.streams.isNotEmpty) {
        renderer.srcObject = e.streams.first;
      }
    };
    renderer.onResize = () {
      if (!closed && ready) {
        notifyListeners();
      }
    };
    renderer.onFirstFrameRendered = () {
      if (!closed) {
        _probe?.cancel();
        ready = true;
        if (const bool.fromEnvironment('BRIDGE_PROBE')) {
          debugPrint('BRIDGE_PROBE first frame');
        }
        notifyListeners();
      }
    };
    pc.onDataChannel = (channel) {
      if (!closed && channel.label == 'sound.v1' && Platform.isIOS) {
        hasSound = true;
        channel.onMessage = (packet) {
          if (!closed && phoneSound && packet.isBinary) {
            unawaited(playback.invokeMethod<void>('packet', packet.binary));
          }
        };
        notifyListeners();
        return;
      }
      if (!closed && channel.label == 'pointer.v1') {
        _pointer = channel;
        return;
      }
      if (closed || channel.label != 'bridge.v1') return;
      _channel = channel;
      channel.onMessage = (msg) {
        if (!closed && !msg.isBinary && msg.text.startsWith("device:")) {
          deviceStatus = msg.text.substring(7);
          notifyListeners();
          return;
        }
        if (!closed &&
            !msg.isBinary &&
            hasSound &&
            (msg.text == 'phoneSound' || msg.text == 'macSound')) {
          phoneSound = msg.text == 'phoneSound';
          startingSound = false;
          if (!phoneSound) {
            unawaited(playback.invokeMethod<void>('stop'));
          }
          notifyListeners();
        }
        if (!closed &&
            !msg.isBinary &&
            msg.text == 'pong' &&
            _clock.isRunning) {
          _probe?.cancel();
          _clock.stop();
          latency = _clock.elapsedMilliseconds;
          notifyListeners();
        }
      };
      _timer = Timer.periodic(const Duration(seconds: 2), (_) {
        if (_clock.isRunning && _clock.elapsed.inSeconds > 8) {
          pause();
          return;
        }
        if (!ready || _clock.isRunning) return;
        _clock
          ..reset()
          ..start();
        send({
          'kind': 'ping',
          'width': renderer.videoWidth,
          'height': renderer.videoHeight,
          if (latency case final int value) 'rtt': value,
        });
      });
    };
    await pc.setRemoteDescription(RTCSessionDescription(offer, 'offer'));
    final complete = Completer<void>();
    pc.onIceGatheringState = (state) {
      if (state == RTCIceGatheringState.RTCIceGatheringStateComplete &&
          !complete.isCompleted) {
        complete.complete();
      }
    };
    await pc.setLocalDescription(await pc.createAnswer());
    if (await pc.getIceGatheringState() !=
        RTCIceGatheringState.RTCIceGatheringStateComplete) {
      try {
        await complete.future.timeout(const Duration(seconds: 12));
      } on TimeoutException {
        if (!internet || closed) rethrow;
        final partial = (await pc.getLocalDescription())?.sdp;
        if (partial == null || !partial.contains(' typ srflx')) rethrow;
      }
    }
    final answer = (await pc.getLocalDescription())?.sdp;
    if (answer == null || closed) throw const FormatException();
    code = ticket == null ? verification(offer, answer) : '';
    if (internet) return answer;
    status = ticket == null
        ? 'Match this code on your Mac before approving'
        : 'Restoring live stream…';
    _socket?.add(jsonEncode({'type': 'answer', 'sdp': answer}));
    notifyListeners();
    return answer;
  }

  Future<void> send(Map<String, Object> event) async {
    final dc = event['kind'] == 'move' ? _pointer : _channel;
    if (closed ||
        !ready ||
        dc == null ||
        dc.state != RTCDataChannelState.RTCDataChannelOpen) {
      return;
    }
    try {
      await dc.send(RTCDataChannelMessage(jsonEncode(event)));
    } catch (_) {
      await end();
    }
  }

  Future<void> end({bool disconnect = false}) async {
    if (disconnect) ticket = null;
    _probe?.cancel();
    if (closed) return;
    closed = true;
    if (phoneSound || startingSound) {
      unawaited(playback.invokeMethod<void>('stop'));
    }
    ready = false;
    code = '';
    if (!status.startsWith('Unable')) status = 'Session ended';
    notifyListeners();
    _timer?.cancel();
    unawaited(_socket?.close(ticket == null ? 1000 : 4000));
    _client?.close();
    await _initialized;
    renderer.srcObject = null;
    for (final release in <Future<void> Function()>[
      if (_peer case final pc?) pc.close,
      if (_peer case final pc?) pc.dispose,
      renderer.dispose,
    ]) {
      try {
        await release().timeout(const Duration(seconds: 2));
      } on Exception catch (error) {
        debugPrint('Bridge cleanup: ${error.runtimeType}');
      }
    }
  }
}
