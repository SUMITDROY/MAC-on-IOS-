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
    case login, busy, transport, expired
    var errorDescription: String? {
      switch self {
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
    if http.statusCode == 409 { throw Failure.busy }
    guard (200...299).contains(http.statusCode), data.count < 200000 else {
      throw path.hasPrefix("/auth") ? Failure.login : Failure.transport
    }
    return data
  }
  func signIn(_ email: String, password: String) async throws {
    struct Config: Decodable { let publishableKey: String }
    struct Token: Decodable { let token: String }
    key = try JSONDecoder().decode(Config.self, from: await request("")).publishableKey
    _ = try await request("/auth/sign-in/email", body: ["email": email, "password": password])
    token = try JSONDecoder().decode(Token.self, from: await request("/auth/token")).token
    guard !token.isEmpty else { throw Failure.login }
  }
  func publish(_ offer: String) async throws {
    _ = try await request("/rest/direct_invites", body: ["id": id, "offer": offer])
    published = true
  }
  func waitForAnswer() async throws -> String {
    struct Row: Decodable { let answer: String }
    let deadline = ContinuousClock.now + .seconds(120)
    while ContinuousClock.now < deadline {
      try await Task.sleep(for: .seconds(2))
      let data = try await request(
        "/rest/direct_invites?id=eq." + id + "&select=answer&answer=not.is.null")
      if let result = try JSONDecoder().decode([Row].self, from: data).first {
        guard result.answer.hasPrefix("v=0"), result.answer.utf8.count <= 65536 else {
          throw Failure.transport
        }
        return result.answer
      }
    }
    throw Failure.expired
  }
  func finish() {
    Task {
      if published { _ = try? await request("/rest/direct_invites?id=eq." + id, delete: true) }
      client.invalidateAndCancel()
    }
  }
}
