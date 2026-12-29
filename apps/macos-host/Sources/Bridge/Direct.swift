import Foundation

private final class RejectRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
}

@MainActor final class Direct {
  static let stun = "stun:stun.kinesisvideo.ap-south-1.amazonaws.com:443"
  enum Failure: LocalizedError {
    case login, busy, transport, expired, temporary, discovery
    var errorDescription: String? {
      switch self {
      case .temporary: "Amplify did not respond. Check your internet connection."
      case .discovery: "No usable network address. Check Wi-Fi or VPN."
      case .login: "Sign-in failed. Check your Bridge account."
      case .busy: "An invitation is already active. Wait two minutes."
      case .transport: "Amplify unavailable. Check your connection."
      case .expired: "Internet invitation expired."
      }
    }
  }
  private let client = URLSession(
    configuration: .ephemeral, delegate: RejectRedirect(), delegateQueue: nil)
  private var key = ""
  private var token = ""
  private let id = UUID().uuidString.lowercased()
  private var published = false
  private func request(_ path: String, body: [String: String]? = nil, delete: Bool = false)
    async throws -> Data
  {
    try Task.checkCancellation()
    let url =
      path.isEmpty
      ? "https://mac-on-ios.amplify.app/client.json"
      : "https://mac-on-ios.backend.amplify.app" + path
    guard let target = URL(string: url) else { throw Failure.transport }
    var req = URLRequest(
      url: target, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
    if !path.isEmpty { req.setValue(key, forHTTPHeaderField: "apikey") }
    if !token.isEmpty { req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    if let body {
      req.httpMethod = "POST"
      req.setValue("application/json", forHTTPHeaderField: "Content-Type")
      req.httpBody = try JSONEncoder().encode(body)
    }
    if delete { req.httpMethod = "DELETE" }
    let (data, response) = try await client.data(for: req)
    guard let http = response as? HTTPURLResponse else { throw Failure.transport }
    if [408, 502, 503, 504].contains(http.statusCode) { throw Failure.temporary }
    if http.statusCode == 409 { throw Failure.busy }
    guard (200...299).contains(http.statusCode), data.count < 200000 else {
      throw path.hasPrefix("/auth") ? Failure.login : Failure.transport
    }
    return data
  }
  static func transient(_ error: Error) -> Bool {
    if case Failure.temporary = error { return true }
    guard let urlError = error as? URLError else { return false }
    return [
      .timedOut, .networkConnectionLost, .cannotConnectToHost, .notConnectedToInternet,
      .cannotFindHost, .dnsLookupFailed,
    ].contains(urlError.code)
  }
  static func readWithRetry<T>(_ read: () async throws -> T) async throws -> T {
    for attempt in 0..<3 {
      do { return try await read() } catch {
        guard transient(error), attempt < 2 else { throw error }
        try await Task.sleep(for: .milliseconds(400 << attempt))
      }
    }
    throw Failure.temporary
  }
  private func get(_ path: String) async throws -> Data {
    try await Self.readWithRetry { try await self.request(path) }
  }
  func signIn(_ email: String, password: String) async throws {
    struct Config: Decodable { let publishableKey: String }
    struct Token: Decodable { let token: String }
    key = try JSONDecoder().decode(Config.self, from: await get("")).publishableKey
    _ = try await request("/auth/sign-in/email", body: ["email": email, "password": password])
    token = try JSONDecoder().decode(Token.self, from: await get("/auth/token")).token
    guard !token.isEmpty else { throw Failure.login }
  }
  func publish(_ offer: String) async throws {
    do {
      try await insert(offer)
    } catch {
      guard Self.transient(error) else { throw error }
      // A lost response may hide a committed insert. Never replace a different offer.
      if try await lookup() == nil {
        do { try await insert(offer) } catch Failure.busy {
          guard try await lookup() != nil else { throw Failure.busy }
        }
      }
    }
    published = true
  }
  private func insert(_ offer: String) async throws {
    _ = try await request("/rest/direct_invites", body: ["id": id, "offer": offer])
  }
  private struct Row: Decodable { let answer: String? }
  private func lookup() async throws -> Row? {
    let data = try await get("/rest/direct_invites?id=eq." + id + "&select=answer")
    return try JSONDecoder().decode([Row].self, from: data).first
  }
  func waitForAnswer(progress: (String) -> Void) async throws -> String {
    let deadline = ContinuousClock.now + .seconds(120)
    var failures = 0
    while ContinuousClock.now < deadline {
      try await Task.sleep(for: .seconds(2))
      do {
        guard let row = try await lookup() else { throw Failure.expired }
        failures = 0
        if let answer = row.answer {
          guard answer.hasPrefix("v=0"), answer.utf8.count <= 65536 else { throw Failure.transport }
          return answer
        }
        let remaining = max(0, ContinuousClock.now.duration(to: deadline).components.seconds)
        progress("Internet · Waiting for phone · \(remaining)s left")
      } catch {
        guard Self.transient(error) else { throw error }
        failures += 1
        progress("Network interrupted · Retrying answer lookup")
      }
    }
    throw failures > 0 ? Failure.temporary : Failure.expired
  }
  func finish() {
    Task {
      if published { _ = try? await request("/rest/direct_invites?id=eq." + id, delete: true) }
      client.invalidateAndCancel()
    }
  }
}
