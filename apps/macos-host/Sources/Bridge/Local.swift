import Cocoa
import CoreImage.CIFilterBuiltins

@MainActor final class Local {
  let process = Process()
  let input = Pipe()
  let output = Pipe()
  func launch(_ data: Data, simulator: Bool) throws {
    guard let script = Bundle.main.url(forResource: "local", withExtension: "cjs"),
      let node = ["/opt/homebrew/bin/node", "/usr/local/bin/node"].first(where: {
        FileManager.default.isExecutableFile(atPath: $0)
      })
    else { throw URLError(.fileDoesNotExist) }
    process.executableURL = URL(fileURLWithPath: node)
    process.arguments = [script.path, simulator ? "simulator" : "lan"]
    process.environment = ["PATH": "/usr/bin:/bin"]
    process.standardInput = input
    process.standardOutput = output
    try process.run()
    try input.fileHandleForWriting.write(contentsOf: data + Data([10]))
  }
  func sendToSimulator(_ invitation: String) throws {
    let launcher = Process()
    launcher.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
    launcher.arguments = [
      "simctl", "launch", "--terminate-running-process", "booted", "dev.bridge.bridge",
    ]
    var env = ProcessInfo.processInfo.environment
    env["SIMCTL_CHILD_BRIDGE_INVITE"] = invitation
    launcher.environment = env
    try launcher.run()
  }
  func send(_ event: Description) throws {
    try input.fileHandleForWriting.write(contentsOf: JSONEncoder().encode(event) + Data([10]))
  }
  func close() {
    try? input.fileHandleForWriting.close()
    if process.isRunning { process.terminate() }
  }
}
func qrImage(_ text: String) -> NSImage? {
  let filter = CIFilter.qrCodeGenerator()
  filter.message = Data(text.utf8)
  filter.correctionLevel = "M"
  guard let qr = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 6, y: 6)),
    let image = CIContext().createCGImage(qr, from: qr.extent)
  else { return nil }
  return NSImage(cgImage: image, size: qr.extent.size)
}
