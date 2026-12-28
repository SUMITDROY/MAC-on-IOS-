import Flutter
import UIKit
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let playback = BridgePlayback()
    let sound = FlutterMethodChannel(name: "dev.bridge/playback", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    sound.setMethodCallHandler { call, result in
      switch call.method {
      case "start": result(playback.start())
      case "stop": playback.stop(); result(nil)
      case "packet":
        if let packet = call.arguments as? FlutterStandardTypedData { playback.enqueue(packet.data) }
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
    #if targetEnvironment(simulator)
    let channel = FlutterMethodChannel(name: "dev.bridge/simulator", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    var invitation = ProcessInfo.processInfo.environment["BRIDGE_INVITE"]
    channel.setMethodCallHandler { call, result in
      guard call.method == "invitation" else { result(FlutterMethodNotImplemented); return }
      result(invitation)
      invitation = nil
    }
    #endif
  }
}

private final class BridgePlayback {
  private let engine = AVAudioEngine()
  private let player = AVAudioPlayerNode()
  private var pending = 0
  private let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
  init() {
    engine.attach(player)
    engine.connect(player, to: engine.mainMixerNode, format: format)
  }
  func start() -> Bool {
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default)
      try session.setActive(true)
      try engine.start()
      player.play()
      return true
    } catch { stop(); return false }
  }
  func enqueue(_ data: Data) {
    guard engine.isRunning, pending < 5, data.count > 0, data.count <= 16384, data.count % 4 == 0 else { return }
    let count = AVAudioFrameCount(data.count / 4)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
          let target = buffer.floatChannelData?[0] else { return }
    buffer.frameLength = count
    data.withUnsafeBytes { src in
      for i in 0..<Int(count) {
        let value = src.loadUnaligned(fromByteOffset: i*4, as: Float.self)
        target[i] = value.isFinite ? min(1,max(-1,value)) : 0
      }
    }
    pending += 1
    player.scheduleBuffer(buffer) { [weak self] in
      DispatchQueue.main.async { if let self { self.pending = max(0, self.pending-1) } }
    }
  }
  func stop() {
    player.stop()
    engine.stop()
    pending = 0
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}
