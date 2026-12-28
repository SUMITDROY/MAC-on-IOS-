# Media path
Mac offers a unified-plan video track and two channels. Each endpoint waits for ICE gathering before sending SDP. The phone answers and attaches the received stream to a contained RTCVideoView. Host checks approval before installing the answer. The main display is captured only after the reliable channel opens. Frames with incomplete ScreenCaptureKit status are ignored. Flutter computes the visible rectangle before mapping gestures.

No STUN or TURN servers are configured. Both peers need mutually reachable candidates. The RTT indicator times application ping to pong every two seconds after video starts. It includes scheduling and excludes rendering. Disconnection ends the session.

References used for setup include [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos), [CGEvent](https://developer.apple.com/documentation/coregraphics/cgevent), [WebRTC negotiation](https://webrtc.org/getting-started/peer-connections), [Apple binary package](https://github.com/stasel/WebRTC) and [Flutter WebRTC](https://pub.dev/packages/flutter_webrtc). Inspect Package.resolved, Podfile.lock and pubspec.lock when changing versions.

## Local quality update
The host now marks its WebRTC video source as screen content. At session start ScreenCaptureKit pointPixelScale converts display points to pixel bounds. Even dimensions preserve aspect ratio without enlarging the native source. The short and long edges both constrain output, including portrait displays.

| Preset | Bounding box | Maximum FPS | Sender ceiling |
| --- | --- | --- | --- |
| Sharp text (default) | 2560 × 1440 | 30 | 18 Mbps |
| Smooth motion | 1920 × 1080 | 60 | 12 Mbps |
| Data saver | 1280 × 720 | 24 | 2.5 Mbps |

Local bandwidth estimation starts at up to 6 Mbps. Sharp text asks WebRTC to preserve resolution during adaptation. Other profiles use balanced degradation. Actual encoder output depends on the codec and congestion. A 16:10 screen can reach 2304 × 1440 in Sharp text mode. A 16:9 screen can reach 2560 × 1440. Both represent four times the pixel count of the original 720p bounds at their respective aspect ratios.

The phone shows received dimensions. The Mac displays capture size separately from the last dimensions reported by the receiver. Tap the magnifier for local pinch zoom and pan, then the check mark to continue control while magnified. Fit returns to 1×. The keyboard button shows the input toolbar. Two-finger movement in control mode scrolls the remote desktop.
