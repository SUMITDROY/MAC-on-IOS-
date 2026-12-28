import XCTest

@testable import Bridge

final class QualityTests: XCTestCase {
  func testReport() throws {
    func decode(_ event: String) throws -> String? {
      try JSONDecoder().decode(Input.self, from: Data(event.utf8)).receiverReport
    }
    XCTAssertEqual(
      try decode(#"{"kind":"ping","width":2304,"height":1440,"rtt":4}"#),
      "Received · 2304 × 1440 · 4 ms RTT")
    XCTAssertNil(try decode(#"{"kind":"ping","width":99999,"height":1440}"#))
    XCTAssertNil(try decode(#"{"kind":"ping"}"#))
  }
  func testRetina() {
    XCTAssertEqual(
      Quality.sharp.size(width: 1440, height: 900, scale: 2), CGSize(width: 2304, height: 1440))
    XCTAssertEqual(
      Quality.sharp.size(width: 1440, height: 900, scale: 1), CGSize(width: 1440, height: 900))
    XCTAssertEqual(
      Quality.fluid.size(width: 1080, height: 1920, scale: 2), CGSize(width: 1080, height: 1920))
    XCTAssertEqual(
      Quality.low.size(width: 1920, height: 1080, scale: 1), CGSize(width: 1280, height: 720))
  }
}
