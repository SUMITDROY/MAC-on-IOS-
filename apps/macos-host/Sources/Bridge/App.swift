import SwiftUI
import WebRTC

@main struct BridgeApp: App {
  @StateObject var session = Session()
  init() { RTCInitializeSSL() }
  var body: some Scene {
    Window("Bridge", id: "pair") {
      Pairing(session: session)
    }.windowResizability(.contentSize)
    MenuBarExtra("Bridge", systemImage: session.live ? "record.circle.fill" : "display") {
      Menu(session: session)
    }
  }
}
struct Menu: View {
  @ObservedObject var session: Session
  @Environment(\.openWindow) var openWindow
  var body: some View {
    Text(session.status)
    Button("Open Bridge") {
      openWindow(id: "pair")
      NSApplication.shared.activate(ignoringOtherApps: true)
    }
    if session.active { Button("Stop / Reject") { session.stop() } }
    Button("Quit Bridge") {
      session.stop()
      NSApplication.shared.terminate(nil)
    }
  }
}
struct Pairing: View {
  @ObservedObject var session: Session
  @State private var email = ""
  @State private var password = ""
  @State private var address = ""
  @State private var launched = false
  @State private var screen = CGPreflightScreenCaptureAccess()
  @State private var control = AXIsProcessTrusted()
  var body: some View {
    VStack(spacing: 16) {
      Image(systemName: session.live ? "record.circle.fill" : "display").font(.largeTitle)
        .foregroundStyle(session.live ? Color.red : Color.accentColor)
      Text("Bridge").font(.largeTitle.bold())
      Text(session.status).multilineTextAlignment(.center)
      if session.live, let report = session.receiverReport {
        Text(report).font(.callout.monospacedDigit())
      }
      Group {
        Toggle("Allow microphone and camera selection", isOn: $session.allowMedia)
        Text(
          "Remember this Mac setting for approved sessions. Apps may override the default mic or camera."
        )
        .font(.caption)
        if !session.deviceStatus.isEmpty { Text(session.deviceStatus).font(.caption) }
      }
      if session.phoneSound { Text("Sound shared with phone") }
      if !session.active {
        Picker("Stream", selection: $session.quality) {
          ForEach(Quality.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        DisclosureGroup("Internet · Direct connection") {
          TextField("Bridge account email", text: $email)
          SecureField("Bridge password", text: $password)
          Button("Start internet pairing") {
            session.internetInvite(
              email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
            password = ""
          }.disabled(email.isEmpty || password.isEmpty)
          Text("Sign in on both devices. Approval on this Mac is required. No paid relay.").font(
            .caption)
        }
        Button("Create Wi-Fi invitation") { session.start() }.buttonStyle(.borderedProminent)
        Button("Connect iPhone Simulator") { session.start(simulator: true) }
        DisclosureGroup("Custom signalling server") {
          TextField("wss://server:8443", text: $address)
          Button("Create server invitation") { session.start(address) }.disabled(address.isEmpty)
        }
      } else {
        if !session.invite.isEmpty && session.code.isEmpty {
          if let image = qrImage(session.invite) {
            Image(nsImage: image).interpolation(.none).resizable().frame(width: 220, height: 220)
              .padding(20).background(.white).accessibilityLabel("Temporary invitation QR code")
          }
          Button("Copy invitation") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(session.invite, forType: .string)
          }
        }
        if !session.code.isEmpty {
          Text(session.code).font(.title.monospaced().bold()).textSelection(.enabled)
          Text("Only approve if this code matches the one on your device.").multilineTextAlignment(
            .center)
          Text(
            session.internet
              ? "Direct internet session. The phone may route Mac audio."
              : "The phone may route Mac audio and reconnect for 5 minutes."
          ).font(.caption)
          Button("Codes match · Allow screen and control") { session.approve() }.buttonStyle(
            .borderedProminent
          ).disabled(!screen || !control)
        }
        Button("Stop / Reject", role: .destructive) { session.stop() }
      }
      if !session.live {
        Divider()
        Text("Screen Recording shares the main display. Accessibility allows clicks and typing.")
          .font(.callout).foregroundStyle(.secondary)
        HStack {
          Button(screen ? "✓ Screen Recording" : "Screen Recording…") {
            if !CGRequestScreenCaptureAccess() { settings("ScreenCapture") }
          }
          Button(control ? "✓ Accessibility" : "Accessibility…") {
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            if !AXIsProcessTrustedWithOptions(options) { settings("Accessibility") }
          }
        }
      }
    }.padding(26).frame(width: 395)
      .onAppear {
        NSApplication.shared.activate(ignoringOtherApps: true)
        if !launched && CommandLine.arguments.contains("--simulator") {
          launched = true
          session.start(simulator: true)
        }
      }
      .task {
        while !Task.isCancelled {
          screen = CGPreflightScreenCaptureAccess()
          control = AXIsProcessTrusted()
          try? await Task.sleep(for: .seconds(1))
        }
      }
  }
  func settings(_ pane: String) {
    if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane)
    {
      NSWorkspace.shared.open(url)
    }
  }
}
