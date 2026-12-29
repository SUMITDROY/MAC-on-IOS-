import Cocoa
import CryptoKit
@preconcurrency import WebRTC

struct Description: Codable { let type, sdp: String }

@MainActor final class Session: NSObject, ObservableObject, RTCDataChannelDelegate {
  @Published var status = "Offline"
  @Published var invite = ""
  @Published var code = ""
  @Published var live = false
  @Published var receiverReport: String?
  @Published var quality = Quality.sharp
  private let factory = RTCPeerConnectionFactory(
    encoderFactory: RTCDefaultVideoEncoderFactory(), decoderFactory: RTCDefaultVideoDecoderFactory()
  )
  private var peer: RTCPeerConnection?
  private var sound: RTCDataChannel?
  private let speakers = SpeakerRoute()
  private var switching: Task<Void, Never>?
  @Published var allowMedia = UserDefaults.standard.bool(forKey: "allowMediaSelection") {
    didSet {
      UserDefaults.standard.set(allowMedia, forKey: "allowMediaSelection")
      deviceStatus = ""
    }
  }
  @Published var deviceStatus = ""
  @Published var phoneSound = false
  private var pointer: RTCDataChannel?
  private var channel: RTCDataChannel?
  private var socket: URLSessionWebSocketTask?
  private var capture: Capture?
  private var work: Task<Void, Never>?
  private var answer: String?
  private var keepAwake: NSObjectProtocol?
  private var approved = false
  private func makeOffer(internet: Bool = false) async throws -> String {
    let config = RTCConfiguration()
    if internet { config.iceServers = [RTCIceServer(urlStrings: [Direct.stun])] }
    config.sdpSemantics = .unifiedPlan
    let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
    guard let pc = factory.peerConnection(with: config, constraints: constraints, delegate: nil)
    else { throw URLError(.cannotConnectToHost) }
    peer = pc
    let source = factory.videoSource(forScreenCast: true)
    let peerID = ObjectIdentifier(pc)
    capture = Capture(source: source) { [weak self] in
      Task { @MainActor in
        if let pc = self?.peer, ObjectIdentifier(pc) == peerID {
          self?.stop("Capture interrupted")
        }
      }
    }
    guard
      pc.add(factory.videoTrack(with: source, trackId: "screen"), streamIds: ["desktop"])
        != nil,
      let dc = pc.dataChannel(
        forLabel: "bridge.v1", configuration: RTCDataChannelConfiguration())
    else { throw URLError(.cannotCreateFile) }
    let options = RTCDataChannelConfiguration()
    options.isOrdered = false
    options.maxRetransmits = 0
    guard let moves = pc.dataChannel(forLabel: "pointer.v1", configuration: options) else {
      throw URLError(.cannotCreateFile)
    }
    sound = pc.dataChannel(forLabel: "sound.v1", configuration: options)
    pointer = moves
    moves.delegate = self
    channel = dc
    dc.delegate = self
    let offer = try await pc.offer(for: constraints)
    try Task.checkCancellation()
    try await pc.setLocalDescription(offer)
    for _ in 0..<100 where pc.iceGatheringState != .complete {
      try await Task.sleep(for: .milliseconds(100))
    }
    try Task.checkCancellation()
    if internet {
      guard let local = pc.localDescription?.sdp, local.contains("a=candidate:"),
        pc.iceGatheringState == .complete || local.contains(" typ srflx")
      else { throw Direct.Failure.discovery }
      return local
    }
    guard pc.iceGatheringState == .complete, let local = pc.localDescription?.sdp else {
      throw URLError(.timedOut)
    }
    return local
  }
  @Published private(set) var internet = false
  func internetInvite(email: String, password: String) {
    guard work == nil else { return }
    internet = true
    status = "Signing in to Bridge"
    work = Task {
      let service = Direct()
      defer { service.finish() }
      do {
        try await service.signIn(email, password: password)
        try Task.checkCancellation()
        status = "Gathering direct network addresses"
        let offer = try await makeOffer(internet: true)
        status = "Publishing internet invitation"
        try await service.publish(offer)
        try Task.checkCancellation()
        status = "Internet · Open Bridge on your phone within 2 minutes"
        let remote = try await service.waitForAnswer { message in
          if !Task.isCancelled { self.status = message }
        }
        try Task.checkCancellation()
        try receive(Description(type: "answer", sdp: remote), local: offer)
        Task { [weak self, weak current = peer] in
          try? await Task.sleep(for: .seconds(90))
          if let self, let current, self.peer === current, !self.approved {
            self.stop("Approval expired")
          }
        }
      } catch {
        if !Task.isCancelled {
          let reason =
            Direct.transient(error)
            ? "Network timeout. Retry on a stable connection." : error.localizedDescription
          stop(status + " · " + reason)
        }
      }
    }
  }
  private var localRelay: Local?
  func start(_ address: String = "", simulator: Bool = false) {
    guard work == nil, let base = URL(string: address.isEmpty ? "wss://localhost" : address),
      base.scheme == "wss", base.host != nil,
      base.query == nil, base.fragment == nil
    else {
      status = "Enter a wss:// server"
      return
    }
    let url = base.appendingPathComponent("v1").appendingPathComponent(
      UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: ""))
    status = "Gathering network addresses"
    work = Task {
      do {
        var local = try await makeOffer()
        if address.isEmpty {
          let relay = Local()
          localRelay = relay
          let data = try JSONEncoder().encode(Description(type: "offer", sdp: local))
          try relay.launch(data, simulator: simulator)
          for try await line in relay.output.fileHandleForReading.bytes.lines {
            try Task.checkCancellation()
            let event = try JSONDecoder().decode(Description.self, from: Data(line.utf8))
            switch event.type {
            case "invite":
              invite = event.sdp
              status = simulator ? "Opening iPhone Simulator" : "Scan to pair · 2 minutes"
              if simulator { try relay.sendToSimulator(invite) }
              Task { [weak self, weak relay] in
                try? await Task.sleep(for: .seconds(120))
                if let relay, self?.localRelay === relay, self?.approved == false {
                  self?.stop("Invitation expired")
                }
              }
            case "answer": try receive(event, local: local)
            case "paused":
              guard approved else { throw URLError(.cancelled) }
              releasePeer()
              status = "Paused · Waiting up to 5 minutes for the same phone"
            case "resume":
              guard approved, peer == nil else { throw URLError(.badServerResponse) }
              status = "Reconnecting"
              local = try await makeOffer()
              try relay.send(Description(type: "offer", sdp: local))
            case "resumedAnswer":
              guard approved, answer == nil else { throw URLError(.badServerResponse) }
              answer = event.sdp
              beginStream()
            default: throw URLError(.badServerResponse)
            }
          }
          if !Task.isCancelled { stop("Local session ended. Check Wi-Fi or try again.") }
          return
        }
        let ws = URLSession.shared.webSocketTask(with: url)
        socket = ws
        ws.maximumMessageSize = 65536
        ws.resume()
        let data = try JSONEncoder().encode(Description(type: "offer", sdp: local))
        try await ws.send(.string(String(decoding: data, as: UTF8.self)))
        try Task.checkCancellation()
        invite = url.absoluteString
        status = "Waiting for phone"
        Task { [weak self] in
          try? await Task.sleep(for: .seconds(120))
          if self?.socket === ws, self?.approved == false { self?.stop("Invitation expired") }
        }
        guard case .string(let message) = try await ws.receive() else {
          throw URLError(.badServerResponse)
        }
        try Task.checkCancellation()
        let remote = try JSONDecoder().decode(Description.self, from: Data(message.utf8))
        try receive(remote, local: local)
        _ = try await ws.receive()
        if !Task.isCancelled { stop("Session ended") }
      } catch { if !Task.isCancelled { stop("Disconnected · \(error.localizedDescription)") } }
    }
  }
  private func receive(_ remote: Description, local: String) throws {
    guard remote.type == "answer" else { throw URLError(.badServerResponse) }
    answer = remote.sdp
    code = SHA256.hash(data: Data((local + remote.sdp).utf8)).prefix(5).map {
      String(format: "%02x", $0)
    }.joined()
    status = "Compare with your phone"
  }
  private var streaming: Task<Void, Never>?
  func approve() {
    guard answer != nil, peer != nil, capture != nil, !code.isEmpty else { return }
    guard CGPreflightScreenCaptureAccess() else {
      _ = CGRequestScreenCaptureAccess()
      status = "Allow Screen Recording, then retry"
      return
    }
    guard AXIsProcessTrusted() else {
      status = "Allow Accessibility, then retry"
      return
    }
    approved = true
    keepAwake = ProcessInfo.processInfo.beginActivity(
      options: [.idleSystemSleepDisabled, .userInitiatedAllowingIdleSystemSleep],
      reason: "Bridge attended session")
    beginStream()
  }
  private func beginStream() {
    guard approved, let answer, let peer, let capture, AXIsProcessTrusted(),
      CGPreflightScreenCaptureAccess()
    else {
      stop("Permissions needed")
      return
    }
    code = ""
    invite = ""
    status = "Connecting"
    streaming = Task {
      do {
        try await peer.setRemoteDescription(RTCSessionDescription(type: .answer, sdp: answer))
        for _ in 0..<150 where channel?.readyState != .open {
          try await Task.sleep(for: .milliseconds(100))
        }
        try Task.checkCancellation()
        guard channel?.readyState == .open else { throw URLError(.timedOut) }
        guard let sender = peer.senders.first(where: { $0.track?.kind == "video" }) else {
          throw URLError(.cannotDecodeContentData)
        }
        quality.tune(sender, peer: peer, local: localRelay != nil)
        let size = try await capture.start(quality: quality)
        try Task.checkCancellation()
        try localRelay?.send(Description(type: "approved", sdp: ""))
        live = true
        status =
          "Sharing main display · Control enabled\n\(Int(size.width)) × \(Int(size.height)) capture · up to \(quality.fps) fps"
        let display = CGMainDisplayID()
        while channel?.readyState == .open, peer.connectionState == .connected,
          AXIsProcessTrusted(), CGMainDisplayID() == display
        {
          try await Task.sleep(for: .milliseconds(250))
        }
        if !Task.isCancelled {
          if let relay = localRelay, AXIsProcessTrusted(), CGMainDisplayID() == display {
            live = false
            try relay.send(Description(type: "pause", sdp: ""))
          } else {
            stop("Session interrupted")
          }
        }
      } catch {
        guard !Task.isCancelled else { return }
        if let localRelay, (error as? URLError)?.code == .timedOut {
          try? localRelay.send(Description(type: "pause", sdp: ""))
        } else {
          stop(
            internet && (error as? URLError)?.code == .timedOut
              ? "Direct connection failed. Try another network. Paid relay is off."
              : "Could not share · \(error.localizedDescription)")
        }
      }
    }
  }
  var active: Bool { work != nil }
  func stop(_ message: String = "Offline") {
    approved = false
    internet = false
    deviceStatus = ""
    if let keepAwake {
      ProcessInfo.processInfo.endActivity(keepAwake)
      self.keepAwake = nil
    }
    work?.cancel()
    work = nil
    releasePeer()
    socket?.cancel(with: .normalClosure, reason: nil)
    socket = nil
    localRelay?.close()
    localRelay = nil
    code = ""
    invite = ""
    status = message
  }
  private func releasePeer() {
    live = false
    receiverReport = nil
    streaming?.cancel()
    streaming = nil
    switching?.cancel()
    switching = nil
    speakers.restore()
    phoneSound = false
    sound?.close()
    sound = nil
    pointer?.delegate = nil
    pointer?.close()
    pointer = nil
    channel?.delegate = nil
    channel?.close()
    channel = nil
    peer?.close()
    peer = nil
    capture?.stream?.stopCapture(completionHandler: nil)
    capture = nil
    answer = nil
  }
  nonisolated func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {}
  nonisolated func dataChannel(
    _ dataChannel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer
  ) {
    guard !buffer.isBinary, buffer.data.count <= 512,
      let input = try? JSONDecoder().decode(Input.self, from: buffer.data)
    else { return }
    let id = ObjectIdentifier(dataChannel)
    Task { @MainActor in
      guard live, let channel else { return }
      if input.kind == .move {
        guard let pointer, ObjectIdentifier(pointer) == id else { return }
        input.apply()
        return
      }
      guard ObjectIdentifier(channel) == id else { return }
      if [.phoneMic, .macMic, .phoneCamera, .macCamera].contains(input.kind) {
        deviceStatus =
          allowMedia
          ? MediaDevices.choose(input.kind) : "Enable device selection in Bridge on the Mac"
        channel.sendData(
          RTCDataBuffer(data: Data(("device:" + deviceStatus).utf8), isBinary: false))
      } else if input.kind == .phoneSound || input.kind == .macSound {
        guard switching == nil, let capture, let sound else { return }
        let enabled = input.kind == .phoneSound
        switching = Task {
          do {
            if enabled && sound.readyState != .open { throw URLError(.notConnectedToInternet) }
            try await capture.setAudio(enabled ? sound : nil)
            try Task.checkCancellation()
            if enabled && !speakers.redirect() { throw URLError(.unsupportedURL) }
            if !enabled { speakers.restore() }
            phoneSound = enabled
          } catch {
            if Task.isCancelled { return }
            speakers.restore()
            phoneSound = false
            try? await capture.setAudio(nil)
          }
          guard !Task.isCancelled else { return }
          switching = nil
          channel.sendData(
            RTCDataBuffer(
              data: Data((phoneSound ? "phoneSound" : "macSound").utf8), isBinary: false))
        }
      } else if input.kind == .ping {
        channel.sendData(RTCDataBuffer(data: Data("pong".utf8), isBinary: false))
        receiverReport = input.receiverReport
      } else {
        input.apply()
      }
    }
  }
}
