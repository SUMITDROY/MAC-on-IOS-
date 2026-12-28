import CoreVideo
@preconcurrency import WebRTC
import XCTest

@testable import Bridge

final class Probe: NSObject, RTCDataChannelDelegate {
  let directory: URL
  init(_ directory: URL) { self.directory = directory }
  func dataChannelDidChangeState(_ channel: RTCDataChannel) {}
  func dataChannel(_ channel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer) {
    guard let input = try? JSONDecoder().decode(Input.self, from: buffer.data) else { return }
    if input.kind == .ping {
      channel.sendData(RTCDataBuffer(data: Data("pong".utf8), isBinary: false))
    }
    if input.kind == .move && channel.label != "pointer.v1" { return }
    if input.kind != .move && channel.label != "bridge.v1" { return }
    if input.kind == .click || input.kind == .right {
      guard let point = input.point(in: CGRect(x: 0, y: 0, width: 641, height: 361)),
        abs(point.x - 320) < 3, abs(point.y - 180) < 3
      else { return }
    }
    if input.kind == .key && input.key != .esc { return }
    let name =
      input.kind == .text
      ? (input.text == "🌍" ? "emoji" : input.text == "A" ? "ascii" : "unknown")
      : input.kind.rawValue
    try? Data().write(to: directory.appendingPathComponent(name))
  }
}
final class Simulator: XCTestCase {
  func testSession() async throws {
    guard let path = ProcessInfo.processInfo.environment["BRIDGE_TEST_DIR"] else {
      throw XCTSkip("Use scripts/simulator.sh")
    }
    let dir = URL(fileURLWithPath: path)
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

    defer { a.close() }
    let source = factory.videoSource(forScreenCast: true)
    let probe = Probe(dir)
    let capturer = RTCVideoCapturer(delegate: source)
    XCTAssertNotNil(
      a.add(factory.videoTrack(with: source, trackId: "screen"), streamIds: ["desktop"]))
    let dc = try XCTUnwrap(
      a.dataChannel(forLabel: "bridge.v1", configuration: RTCDataChannelConfiguration()))
    let options = RTCDataChannelConfiguration()
    options.isOrdered = false
    options.maxRetransmits = 0
    let move = try XCTUnwrap(a.dataChannel(forLabel: "pointer.v1", configuration: options))
    dc.delegate = probe
    move.delegate = probe
    defer { withExtendedLifetime(probe) {} }
    try await a.setLocalDescription(a.offer(for: constraints))
    for _ in 0..<100 where a.iceGatheringState != .complete {
      try await Task.sleep(for: .milliseconds(50))
    }
    try XCTUnwrap(a.localDescription?.sdp).write(
      to: dir.appendingPathComponent("offer"), atomically: true, encoding: .utf8)
    let file = dir.appendingPathComponent("answer")
    for _ in 0..<1800 where !FileManager.default.fileExists(atPath: file.path) {
      try await Task.sleep(for: .milliseconds(100))
    }
    try await a.setRemoteDescription(
      RTCSessionDescription(type: .answer, sdp: String(contentsOf: file, encoding: .utf8)))
    let sender = try XCTUnwrap(a.senders.first(where: { $0.track?.kind == "video" }))
    Quality.sharp.tune(sender, peer: a, local: true)
    let expected = ["click", "right", "move", "key", "ascii", "emoji", "ping"]
    for i in 0..<600 {
      if dc.readyState == .closed { break }
      var pixel: CVPixelBuffer?
      let attrs = [kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: String]]
      guard
        CVPixelBufferCreate(
          nil, 2560, 1440, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &pixel)
          == 0, let pixel
      else { return XCTFail("buffer") }
      CVPixelBufferLockBaseAddress(pixel, [])
      let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(pixel))
      let colors: [UInt32] = [0xff12_3049, 0xff16_858a, 0xff73_dec1, 0xfff9_df98, 0xffed_7966]
      for row in 0..<1440 {
        let line = base.advanced(by: row * CVPixelBufferGetBytesPerRow(pixel)).assumingMemoryBound(
          to: UInt32.self)
        for band in 0..<5 {
          line.advanced(by: band * 512).update(repeating: colors[band], count: 512)
        }
        line.advanced(by: (i * 24) % 2540).update(repeating: 0xffff_ffff, count: 12)
      }
      CVPixelBufferUnlockBaseAddress(pixel, [])
      source.capturer(
        capturer,
        didCapture: RTCVideoFrame(
          buffer: RTCCVPixelBuffer(pixelBuffer: pixel), rotation: ._0,
          timeStampNs: Int64(DispatchTime.now().uptimeNanoseconds)))
      try await Task.sleep(for: .milliseconds(50))
    }
    for name in expected {
      XCTAssertTrue(
        FileManager.default.fileExists(atPath: dir.appendingPathComponent(name).path),
        "Missing " + name)
    }
    XCTAssertEqual(dc.readyState, .closed)
  }
}
