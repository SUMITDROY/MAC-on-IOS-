@preconcurrency import WebRTC
import XCTest

@testable import Bridge

final class DirectTests: XCTestCase {
  @MainActor func testTimeoutRecovery() async throws {
    var attempts = 0
    let value: String = try await Direct.readWithRetry {
      attempts += 1
      if attempts == 1 { throw URLError(.timedOut) }
      return "received"
    }
    XCTAssertEqual(value, "received")
    XCTAssertEqual(attempts, 2)
    XCTAssertFalse(Direct.transient(Direct.Failure.login))
    XCTAssertFalse(Direct.transient(URLError(.serverCertificateUntrusted)))
    XCTAssertFalse(Direct.transient(CancellationError()))
  }
  @MainActor func testLiveGathering() async throws {
    guard ProcessInfo.processInfo.environment["BRIDGE_TEST_STUN"] == "1" else {
      throw XCTSkip("Set BRIDGE_TEST_STUN=1 for the AWS STUN test")
    }
    RTCInitializeSSL()
    let config = RTCConfiguration()
    config.iceServers = [RTCIceServer(urlStrings: [Direct.stun])]
    config.sdpSemantics = .unifiedPlan
    let factory = RTCPeerConnectionFactory(
      encoderFactory: RTCDefaultVideoEncoderFactory(),
      decoderFactory: RTCDefaultVideoDecoderFactory())
    let c = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
    let pc = try XCTUnwrap(factory.peerConnection(with: config, constraints: c, delegate: nil))
    defer { pc.close() }
    let source = factory.videoSource(forScreenCast: true)
    _ = pc.add(factory.videoTrack(with: source, trackId: "screen"), streamIds: ["desktop"])
    let channel = try XCTUnwrap(
      pc.dataChannel(forLabel: "bridge.v1", configuration: RTCDataChannelConfiguration()))
    defer { withExtendedLifetime(channel) {} }
    try await pc.setLocalDescription(pc.offer(for: c))
    for n in 1...250 {
      try await Task.sleep(for: .milliseconds(100))
      let sdp = pc.localDescription?.sdp ?? ""
      if n == 1 || n % 50 == 0 || pc.iceGatheringState == .complete {
        print(
          "ICE tick", n, "complete", pc.iceGatheringState == .complete, "host",
          sdp.contains(" typ host"), "public", sdp.contains(" typ srflx"))
      }
      if pc.iceGatheringState == .complete { break }
    }
    XCTAssertTrue(pc.localDescription?.sdp.contains(" typ srflx") == true)
  }
}
