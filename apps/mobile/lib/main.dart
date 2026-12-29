import 'direct.dart';
import 'dart:async';
import 'desktop_scroll.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'link.dart';
import 'protocol.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Bridge',
    theme: ThemeData(colorSchemeSeed: Colors.indigo),
    darkTheme: ThemeData(
      brightness: Brightness.dark,
      colorSchemeSeed: Colors.indigo,
    ),
    home: const Home(),
  ),
);

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 410),
            child: const JoinForm(),
          ),
        ),
      ),
    ),
  );
}

class JoinForm extends StatefulWidget {
  const JoinForm({super.key});
  @override
  State<JoinForm> createState() => _JoinFormState();
}

class _JoinFormState extends State<JoinForm> {
  final field = TextEditingController();
  final email = TextEditingController(), password = TextEditingController();
  DirectClient? signingIn;
  String loginState = 'Signing in…';
  Future<void> internet() async {
    if (signingIn != null) return;
    final client = DirectClient();
    setState(() {
      signingIn = client;
      loginState = 'Signing in…';
      error = null;
    });
    try {
      final pending = client.login(
        email.text.trim(),
        password.text,
        progress: (message) {
          if (mounted && signingIn == client) {
            setState(() => loginState = message);
          }
        },
      );
      password.clear();
      final offer = await pending;
      if (!mounted) {
        client.close();
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Desktop(directEndpoint, direct: (client, offer)),
        ),
      );
    } catch (failure) {
      client.close();
      if (mounted) {
        setState(
          () => error = failure is DirectFailure
              ? failure.message
              : 'Cannot reach Bridge. Check your internet connection.',
        );
      }
    } finally {
      if (mounted) setState(() => signingIn = null);
    }
  }

  String? error;
  @override
  void initState() {
    super.initState();
    if (Platform.isIOS) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final raw = await const MethodChannel(
            'dev.bridge/simulator',
          ).invokeMethod<String>('invitation');
          if (mounted && raw != null && invitation(raw)?.host == '127.0.0.1') {
            join(raw);
          }
        } on MissingPluginException {
          return;
        }
      });
    }
  }

  void join(String raw) {
    final uri = invitation(raw);
    if (uri == null) {
      setState(() => error = 'Paste a valid Bridge invitation');
      return;
    }
    field.clear();
    setState(() => error = null);
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => Desktop(uri)),
    );
  }

  Future<void> scan() async {
    var found = false;
    final value = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Scan Mac invitation')),
          body: MobileScanner(
            onDetect: (capture) {
              if (found) return;
              for (final item in capture.barcodes) {
                final raw = item.rawValue;
                if (raw != null && invitation(raw) != null) {
                  found = true;
                  Navigator.pop(context, raw);
                  break;
                }
              }
            },
          ),
        ),
      ),
    );
    if (mounted && value != null) {
      join(value);
    }
  }

  @override
  void dispose() {
    signingIn?.close();
    email.dispose();
    password.dispose();
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Icon(
        Icons.desktop_mac_rounded,
        size: 52,
        color: Theme.of(context).colorScheme.primary,
      ),
      const SizedBox(height: 20),
      Text(
        'Bridge',
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 12),
      const Text(
        'Create an invitation in the Mac menu bar. Scan the QR code or paste it here, then compare the codes on both screens.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 24),
      ExpansionTile(
        title: const Text('Internet · Direct connection'),
        children: [
          const Text(
            'Start internet pairing on the Mac. Sign in with the same Bridge account. No paid relay.',
          ),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Bridge email'),
          ),
          TextField(
            controller: password,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'Bridge password'),
          ),
          FilledButton(
            onPressed: signingIn == null ? internet : null,
            child: Text(
              signingIn == null ? 'Connect over internet' : loginState,
            ),
          ),
          if (error != null) Text(error!),
        ],
      ),
      OutlinedButton.icon(
        onPressed: signingIn == null ? scan : null,
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scan Mac QR code'),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: field,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: 'Mac invitation',
          errorText: error,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () => join(field.text),
        icon: const Icon(Icons.arrow_forward),
        label: const Text('Connect'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      ),
    ],
  );
}

class Desktop extends StatefulWidget {
  final Uri uri;
  final (DirectClient, DirectOffer)? direct;
  const Desktop(this.uri, {super.key, this.direct});
  @override
  State<Desktop> createState() => _DesktopState();
}

class _DesktopState extends State<Desktop> with WidgetsBindingObserver {
  var link = DesktopLink();
  bool pad = false, background = false, fit = false, exiting = false;
  Completer<void>? foreground;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      background = true;
      foreground ??= Completer<void>();
    } else if (state == AppLifecycleState.resumed && background) {
      background = false;
      foreground?.complete();
      foreground = null;
      link.checkLiveness();
    }
  }

  Future<void> runSession() async {
    int delay = 1;
    DateTime? until;
    while (mounted && !exiting) {
      if (widget.direct case (final client, final offer)) {
        await link.connectDirect(client, offer);
        return;
      }
      await link.connect(widget.uri);
      if (!mounted || exiting || link.ticket == null) return;
      if (link.receivedTicket) {
        until = null;
        delay = 1;
      }
      until ??= DateTime.now().add(const Duration(minutes: 5));
      setState(() {
        link.status = 'Reconnecting…';
        keyboard = false;
      });
      if (!background && !link.receivedTicket) {
        await Future<void>.delayed(Duration(seconds: delay));
      }
      if (background) await foreground?.future;
      if (!mounted || exiting) return;
      if (DateTime.now().isAfter(until)) {
        setState(() {
          link.status = 'Session expired. Scan a new invitation.';
          link.ticket = null;
        });
        return;
      }
      if (delay < 8) delay *= 2;
      setState(() => link = DesktopLink(ticket: link.ticket));
    }
  }

  final zoom = TransformationController();
  bool adjusting = false, keyboard = false;
  void resetView() {
    zoom.value = Matrix4.identity();
  }

  final text = TextEditingController(text: '\u200b');
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    runSession();
  }

  @override
  void dispose() {
    exiting = true;
    foreground?.complete();
    WidgetsBinding.instance.removeObserver(this);
    zoom.dispose();
    link.end(disconnect: true);
    text.dispose();
    super.dispose();
  }

  double? previousViewportWidth;
  Widget surface() => LayoutBuilder(
    builder: (context, c) {
      final ratio = link.renderer.videoWidth / link.renderer.videoHeight;
      final fill =
          !fit && c.maxWidth > c.maxHeight && ratio.isFinite && ratio > 0;
      final height = fill
          ? (c.maxWidth / ratio).clamp(c.maxHeight, double.infinity)
          : c.maxHeight;
      final viewport = c.maxWidth;
      if (previousViewportWidth != viewport) {
        previousViewportWidth = viewport;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && previousViewportWidth == viewport) resetView();
        });
      }
      void point(Offset pos, String kind) {
        if (pad) {
          if (kind != 'move') {
            link.send({'kind': kind == 'right' ? 'secondary' : 'tap'});
          }
          return;
        }
        final p = normalize(
          pos,
          Size(c.maxWidth, height),
          link.renderer.videoWidth / link.renderer.videoHeight,
        );
        if (p != null) link.send({'kind': kind, 'x': p.dx, 'y': p.dy});
      }

      return DesktopScroll(
        controller: zoom,
        contentHeight: height,
        child: InteractiveViewer(
          constrained: false,
          transformationController: zoom,
          minScale: 1,
          maxScale: 6,
          panEnabled: adjusting,
          scaleEnabled: adjusting,
          child: SizedBox(
            width: c.maxWidth,
            height: height,
            child: IgnorePointer(
              ignoring: adjusting,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleUpdate: (e) {
                  if (e.pointerCount == 1) {
                    if (pad) {
                      link.send({
                        'kind': 'relative',
                        'x': e.focalPointDelta.dx * 2,
                        'y': e.focalPointDelta.dy * 2,
                      });
                    } else {
                      point(e.localFocalPoint, 'move');
                    }
                  }
                  if (e.pointerCount == 2) {
                    link.send({
                      'kind': 'scroll',
                      'delta': e.focalPointDelta.dy.round().clamp(-200, 200),
                    });
                  }
                },
                onTapUp: (e) => point(e.localPosition, 'click'),
                onLongPressStart: (e) => point(e.localPosition, 'right'),
                child: RTCVideoView(
                  link.renderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Padding(
      padding: MediaQuery.orientationOf(context) == Orientation.landscape
          ? EdgeInsets.zero
          : MediaQuery.paddingOf(context),
      child: ListenableBuilder(
        listenable: link,
        builder: (context, child) => Column(
          children: [
            SafeArea(
              top: false,
              bottom: false,
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                  if (!link.ready)
                    const Text('Bridge', style: TextStyle(color: Colors.white)),
                  if (link.ready) ...[
                    Expanded(
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${link.renderer.videoWidth}×${link.renderer.videoHeight}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: adjusting ? 'Resume control' : 'Zoom and pan',
                      onPressed: () => setState(() => adjusting = !adjusting),
                      icon: Icon(
                        adjusting ? Icons.check_circle : Icons.zoom_in,
                        color: adjusting
                            ? Colors.lightBlueAccent
                            : Colors.white,
                      ),
                    ),
                    IconButton(
                      tooltip: fit ? 'Fill width' : 'Fit desktop',
                      onPressed: () {
                        resetView();
                        setState(() => fit = !fit);
                      },
                      icon: Icon(
                        fit ? Icons.swap_horiz : Icons.fit_screen,
                        color: Colors.white,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: "Mac devices",
                      icon: Icon(
                        link.phoneSound ? Icons.phone_iphone : Icons.tune,
                        color: Colors.white,
                      ),
                      onSelected: (choice) {
                        if (choice == "sound") {
                          link.toggleSound();
                        } else {
                          setState(
                            () => link.deviceStatus = 'Checking Mac device…',
                          );
                          link.send({'kind': choice});
                        }
                      },
                      itemBuilder: (_) => [
                        if (link.hasSound)
                          PopupMenuItem(
                            value: "sound",
                            child: Text(
                              link.phoneSound
                                  ? "Play on Mac"
                                  : "Play on iPhone",
                            ),
                          ),
                        const PopupMenuItem(
                          value: "macMic",
                          child: Text("Mic · Mac"),
                        ),
                        const PopupMenuItem(
                          value: "phoneMic",
                          child: Text("Mic · iPhone (Continuity)"),
                        ),
                        const PopupMenuItem(
                          value: "macCamera",
                          child: Text("Camera · Mac"),
                        ),
                        const PopupMenuItem(
                          value: "phoneCamera",
                          child: Text("Camera · iPhone (Continuity)"),
                        ),
                      ],
                    ),
                    IconButton(
                      tooltip: 'Trackpad',
                      onPressed: () => setState(() {
                        pad = !pad;
                        adjusting = false;
                      }),
                      icon: Icon(
                        Icons.touch_app,
                        color: pad ? Colors.lightBlueAccent : Colors.white,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Keyboard',
                      onPressed: () => setState(() => keyboard = !keyboard),
                      icon: Icon(
                        Icons.keyboard,
                        color: keyboard ? Colors.lightBlueAccent : Colors.white,
                      ),
                    ),
                  ] else
                    const Spacer(),
                  if (link.receivedTicket)
                    Text(
                      '${link.latency} ms RTT    ',
                      style: const TextStyle(color: Colors.white70),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!link.closed) surface(),
                  if (!link.ready)
                    ColoredBox(
                      color: Colors.black,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            '${link.status}\n\n${link.code}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (link.ready && link.deviceStatus.isNotEmpty)
              InkWell(
                onTap: () => setState(() => link.deviceStatus = ""),
                child: Text(
                  link.deviceStatus,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            if (link.ready && adjusting)
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Pinch to zoom · Drag to pan · Tap ✓ to control',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            if (link.ready && keyboard)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final key in [
                      'esc',
                      'tab',
                      'left',
                      'up',
                      'down',
                      'right',
                      'delete',
                      'enter',
                    ])
                      TextButton(
                        onPressed: () => link.send({'kind': 'key', 'key': key}),
                        child: Text(
                          key,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            if (link.ready && keyboard)
              TextField(
                controller: text,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: '  Type on Mac',
                  hintStyle: TextStyle(color: Colors.white60),
                ),
                textInputAction: TextInputAction.send,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (s) async {
                  if (text.value.composing.isValid &&
                      !text.value.composing.isCollapsed) {
                    return;
                  }
                  text.value = const TextEditingValue(
                    text: '\u200b',
                    selection: TextSelection.collapsed(offset: 1),
                  );
                  if (s.isEmpty) {
                    await link.send({'kind': 'key', 'key': 'delete'});
                    return;
                  }
                  final target = link;
                  for (final rune in s.replaceFirst('\u200b', '').runes) {
                    await target.send({
                      'kind': 'text',
                      'text': String.fromCharCode(rune),
                    });
                  }
                },
                onSubmitted: (_) => link.send({'kind': 'key', 'key': 'enter'}),
              ),
          ],
        ),
      ),
    ),
  );
}
