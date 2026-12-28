import Foundation
import WebRTC

enum Quality: String, CaseIterable {
  case sharp = "Sharp text · 1440p / 30"
  case fluid = "Smooth motion · 1080p / 60"
  case low = "Data saver · 720p / 24"
  var fps: Int {
    switch self {
    case .sharp: 30
    case .fluid: 60
    case .low: 24
    }
  }
  var ceiling: Int {
    switch self {
    case .sharp: 18_000_000
    case .fluid: 12_000_000
    case .low: 2_500_000
    }
  }
  func size(width: Int, height: Int, scale: Double) -> CGSize {
    let maxShort: Double =
      switch self {
      case .sharp: 1440
      case .fluid: 1080
      case .low: 720
      }
    let factor = min(
      scale, maxShort / Double(min(width, height)), maxShort * 16 / 9 / Double(max(width, height)))
    func even(_ v: Int) -> Int { max(2, Int((Double(v) * factor / 2).rounded(.down)) * 2) }
    return CGSize(width: even(width), height: even(height))
  }
  func tune(_ sender: RTCRtpSender, peer: RTCPeerConnection, local: Bool) {
    let p = sender.parameters
    p.degradationPreference = NSNumber(
      value: (self == .sharp ? RTCDegradationPreference.maintainResolution : .balanced).rawValue)
    for encoding in p.encodings {
      encoding.maxBitrateBps = NSNumber(value: ceiling)
      encoding.maxFramerate = NSNumber(value: fps)
      encoding.scaleResolutionDownBy = 1
    }
    sender.parameters = p
    let initial = min(ceiling, local ? 6_000_000 : 1_500_000)
    _ = peer.setBweMinBitrateBps(
      nil, currentBitrateBps: NSNumber(value: initial), maxBitrateBps: NSNumber(value: ceiling))
  }
}
