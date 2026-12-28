import ScreenCaptureKit
import WebRTC

final class Capture: NSObject, SCStreamOutput, SCStreamDelegate {
  private var sound: SoundOutput?
  @MainActor func setAudio(_ channel: RTCDataChannel?) async throws {
    guard let stream, let configuration else { return }
    if let sound {
      try stream.removeStreamOutput(sound, type: .audio)
      self.sound = nil
    }
    if let channel {
      let output = SoundOutput(channel)
      try stream.addStreamOutput(
        output, type: .audio, sampleHandlerQueue: DispatchQueue(label: "bridge.audio"))
      sound = output
    }
    configuration.capturesAudio = channel != nil
    try await stream.updateConfiguration(configuration)
  }
  private var configuration: SCStreamConfiguration?
  let source: RTCVideoSource
  let capturer: RTCVideoCapturer
  var stream: SCStream?
  let failed: @Sendable () -> Void
  init(source: RTCVideoSource, failed: @escaping @Sendable () -> Void) {
    self.source = source
    self.capturer = RTCVideoCapturer(delegate: source)
    self.failed = failed
  }
  @MainActor func start(quality: Quality) async throws -> CGSize {
    let content = try await SCShareableContent.excludingDesktopWindows(
      false, onScreenWindowsOnly: true)
    guard let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() }) else {
      throw URLError(.resourceUnavailable)
    }
    try Task.checkCancellation()
    let config = SCStreamConfiguration()
    let filter = SCContentFilter(display: display, excludingWindows: [])
    let size = quality.size(
      width: display.width, height: display.height, scale: Double(filter.pointPixelScale))
    config.width = Int(size.width)
    config.height = Int(size.height)
    config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    config.minimumFrameInterval = CMTime(value: 1, timescale: Int32(quality.fps))
    config.queueDepth = 3
    config.showsCursor = true
    config.sampleRate = 48000
    config.channelCount = 1
    config.excludesCurrentProcessAudio = true
    configuration = config
    let session = SCStream(
      filter: filter, configuration: config,
      delegate: self)
    try session.addStreamOutput(
      self, type: .screen,
      sampleHandlerQueue: DispatchQueue(label: "bridge.capture", qos: .userInteractive))
    stream = session
    try await session.startCapture()
    if Task.isCancelled { try await session.stopCapture() }
    return size
  }
  func stream(_ stream: SCStream, didStopWithError error: Error) { failed() }
  func stream(
    _ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
    of type: SCStreamOutputType
  ) {
    guard type == .screen, sampleBuffer.isValid,
      let attachments = CMSampleBufferGetSampleAttachmentsArray(
        sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
      let status = attachments.first?[.status] as? Int, status == SCFrameStatus.complete.rawValue,
      let image = sampleBuffer.imageBuffer
    else { return }
    let frame = RTCVideoFrame(
      buffer: RTCCVPixelBuffer(pixelBuffer: image), rotation: ._0,
      timeStampNs: Int64(DispatchTime.now().uptimeNanoseconds))
    source.capturer(capturer, didCapture: frame)
  }
}
