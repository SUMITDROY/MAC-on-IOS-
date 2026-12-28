import CoreVideo
@preconcurrency import WebRTC
import XCTest

@testable import Bridge

final class Sink: NSObject, RTCVideoRenderer {
  let signal = DispatchSemaphore(value: 0)
  func setSize(_ size: CGSize) {}
  func renderFrame(_ frame: RTCVideoFrame?) {
    if frame?.width == 640 && frame?.height == 360 { signal.signal() }
  }
}

final class Echo: NSObject, RTCDataChannelDelegate {
  func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {}
  func dataChannel(_ dataChannel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer) {
    dataChannel.sendData(buffer)
  }
}
final class Receiver: NSObject, RTCDataChannelDelegate {
  let signal = DispatchSemaphore(value: 0)
  func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {}
  func dataChannel(_ dataChannel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer) {
    if buffer.data == Data("ping".utf8) { signal.signal() }
  }
}
final class Transport: XCTestCase {
  func testMapping() throws {
    let rect = CGRect(x: -100, y: 0, width: 101, height: 201)
    for (raw, expected) in [
      ("0.5", CGPoint(x: -50, y: 100)), ("1", CGPoint(x: 0, y: 100)), ("1.1", nil),
    ] {
      let data = Data("{\"kind\":\"click\",\"x\":\(raw),\"y\":0.5}".utf8)
      XCTAssertEqual(try JSONDecoder().decode(Input.self, from: data).point(in: rect), expected)
    }
  }
  func testRTC() async throws {
    RTCInitializeSSL()
    let factory = RTCPeerConnectionFactory(
      encoderFactory: RTCDefaultVideoEncoderFactory(),
      decoderFactory: RTCDefaultVideoDecoderFactory())
    let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
    func make() throws -> RTCPeerConnection {
      let config = RTCConfiguration()
      config.sdpSemantics = .unifiedPlan
      return try XCTUnwrap(
        factory.peerConnection(with: config, constraints: constraints, delegate: nil))
    }
    let a = try make()
    let b = try make()
    defer {
      a.close()
      b.close()
    }
    let source = factory.videoSource()
    let capturer = RTCVideoCapturer(delegate: source)
    XCTAssertNotNil(
      a.add(factory.videoTrack(with: source, trackId: "screen"), streamIds: ["desktop"]))
    let config = RTCDataChannelConfiguration()
    config.isNegotiated = true
    config.channelId = 0
    let x = try XCTUnwrap(a.dataChannel(forLabel: "bridge.v1", configuration: config))
    let y = try XCTUnwrap(b.dataChannel(forLabel: "bridge.v1", configuration: config))
    let echo = Echo()
    let receiver = Receiver()
    y.delegate = echo
    x.delegate = receiver
    defer {
      withExtendedLifetime(echo) {}
      x.delegate = nil
      y.delegate = nil
    }
    func exchange(
      _ pc: RTCPeerConnection, _ other: RTCPeerConnection, _ desc: RTCSessionDescription
    ) async throws {
      try await pc.setLocalDescription(desc)
      for _ in 0..<100 where pc.iceGatheringState != .complete {
        try await Task.sleep(for: .milliseconds(50))
      }
      try await other.setRemoteDescription(XCTUnwrap(pc.localDescription))
    }
    try await exchange(a, b, a.offer(for: constraints))
    try await exchange(b, a, b.answer(for: constraints))
    for _ in 0..<100 where x.readyState != .open || y.readyState != .open {
      try await Task.sleep(for: .milliseconds(50))
    }
    guard x.readyState == .open else { return XCTFail("ICE failed") }
    var times = [Double]()
    for i in 0...100 {
      let start = DispatchTime.now().uptimeNanoseconds
      XCTAssertTrue(x.sendData(RTCDataBuffer(data: Data("ping".utf8), isBinary: false)))
      let signal = receiver.signal
      let ok = await withCheckedContinuation { continuation in
        DispatchQueue.global().async {
          continuation.resume(returning: signal.wait(timeout: .now() + 2) == .success)
        }
      }
      guard ok else {
        return XCTFail("echo timeout")
      }
      if i > 0 { times.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6) }
    }
    times.sort()
    print("WebRTC RTT ms p50/p95", times[49], times[94])
    let remote = try XCTUnwrap(b.receivers.compactMap { $0.track as? RTCVideoTrack }.first)
    let sink = Sink()
    remote.add(sink)
    defer { remote.remove(sink) }
    var pixel: CVPixelBuffer?
    let attrs = [kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: String]]
    XCTAssertEqual(
      CVPixelBufferCreate(
        nil, 640, 360, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, attrs as CFDictionary,
        &pixel), kCVReturnSuccess)
    let buffer = RTCCVPixelBuffer(pixelBuffer: try XCTUnwrap(pixel))
    for _ in 0..<20 {
      source.capturer(
        capturer,
        didCapture: RTCVideoFrame(
          buffer: buffer, rotation: ._0, timeStampNs: Int64(DispatchTime.now().uptimeNanoseconds)))
      try await Task.sleep(for: .milliseconds(40))
    }
    try await Task.sleep(for: .milliseconds(300))
    let initial = sink.signal
    func drain() -> Int {
      var n = 0
      while initial.wait(timeout: .now()) == .success { n += 1 }
      return n
    }
    let count = drain()
    print("Warm frames", count)
    var frames = [Double]()
    for i in 0...30 {
      let start = DispatchTime.now().uptimeNanoseconds
      source.capturer(
        capturer,
        didCapture: RTCVideoFrame(buffer: buffer, rotation: ._0, timeStampNs: Int64(start)))
      let signal = sink.signal
      let ok = await withCheckedContinuation { continuation in
        DispatchQueue.global().async {
          continuation.resume(returning: signal.wait(timeout: .now() + 2) == .success)
        }
      }
      guard ok else { return XCTFail("decoded frame timeout at \(i)") }
      if i > 0 { frames.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6) }
      try await Task.sleep(for: .milliseconds(40))
    }
    frames.sort()
    print("640x360 source to renderer ms p50/p95", frames[14], frames[28])
  }
}
