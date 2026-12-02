import Foundation

enum ServiceError: Error, LocalizedError {
    case badStatus(Int, String)
    case decode(Error)
    case missingURL

    var errorDescription: String? {
        switch self {
        case .badStatus(let code, let body): return "HTTP \(code): \(body)"
        case .decode(let e): return "decode failed: \(e.localizedDescription)"
        case .missingURL: return "service URL not set"
        }
    }
}

struct ServiceClient {
    var baseURL: String { AppSettings.serviceURL }
    var token: String { AppSettings.apiToken }

    private func request(_ method: String, _ path: String, body: Data? = nil, auth: Bool = true) async throws -> Data {
        guard let url = URL(string: baseURL + path) else { throw ServiceError.missingURL }
        var req = URLRequest(url: url)
        req.httpMethod = method
        if auth, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw ServiceError.badStatus(0, "no response")
        }
        if !(200..<300).contains(http.statusCode) {
            let snippet = String(data: data, encoding: .utf8) ?? ""
            throw ServiceError.badStatus(http.statusCode, snippet)
        }
        return data
    }

    // MARK: - Account

    /// Confirms the stored server URL + API key resolve to an account.
    func me() async throws -> Account {
        let data = try await request("GET", "/listeners/me")
        return try decoder.decode(Account.self, from: data)
    }

    // MARK: - Listeners

    struct ListenersResponse: Codable { let listeners: [Listener] }

    func listListeners() async throws -> [Listener] {
        let data = try await request("GET", "/listeners/")
        return try decoder.decode(ListenersResponse.self, from: data).listeners
    }

    struct CreateListenerBody: Codable {
        let name: String
        let description: String?
        let notification_config: NotificationConfig?
        let is_enabled: Bool?
    }

    func createListener(name: String, config: NotificationConfig = .empty) async throws -> Listener {
        let body = CreateListenerBody(name: name, description: nil, notification_config: config, is_enabled: true)
        let data = try await request("POST", "/listeners/", body: try encoder.encode(body))
        return try decoder.decode(Listener.self, from: data)
    }

    struct UpdateListenerBody: Codable {
        let name: String?
        let description: String?
        let notification_config: NotificationConfig?
        let is_enabled: Bool?
    }

    func updateListener(id: String, name: String? = nil, config: NotificationConfig? = nil, isEnabled: Bool? = nil) async throws -> Listener {
        let body = UpdateListenerBody(name: name, description: nil, notification_config: config, is_enabled: isEnabled)
        let data = try await request("PATCH", "/listeners/\(id)", body: try encoder.encode(body))
        return try decoder.decode(Listener.self, from: data)
    }

    func deleteListener(id: String) async throws {
        _ = try await request("DELETE", "/listeners/\(id)")
    }

    // MARK: - Webhooks

    struct PollResponse: Codable { let webhooks: [Payload]; let count: Int }
    struct RecentResponse: Codable { let webhooks: [Payload] }

    /// Returns the undelivered payloads for this account.
    func poll(limit: Int = 25) async throws -> [Payload] {
        let data = try await request("GET", "/webhooks/poll?limit=\(limit)")
        return try decoder.decode(PollResponse.self, from: data).webhooks
    }

    func markDelivered(id: String) async throws {
        _ = try await request("POST", "/webhooks/\(id)/delivered")
    }

    struct TemplateSuggestion: Codable { let title: String; let body: String; let filter: String? }

    /// Ask the backend (Claude, if ANTHROPIC_API_KEY is set there) to suggest
    /// title/body/filter from a sample payload. `sample` is a JSON object (the
    /// payload context).
    func suggestTemplate(sample: Data) async throws -> TemplateSuggestion {
        let wrapped = try JSONSerialization.jsonObject(with: sample)
        let body = try JSONSerialization.data(withJSONObject: ["sample": wrapped])
        let data = try await request("POST", "/listeners/suggest-template", body: body)
        return try decoder.decode(TemplateSuggestion.self, from: data)
    }

    func recentPayloads(listenerId: String, limit: Int = 20) async throws -> [Payload] {
        let data = try await request("GET", "/webhooks/listener/\(listenerId)/recent?limit=\(limit)")
        return try decoder.decode(RecentResponse.self, from: data).webhooks
    }

    func recentAll(limit: Int = 50) async throws -> [Payload] {
        let data = try await request("GET", "/webhooks/recent?limit=\(limit)")
        return try decoder.decode(RecentResponse.self, from: data).webhooks
    }

    func health() async throws -> Bool {
        guard let url = URL(string: baseURL + "/health") else { return false }
        let (_, resp) = try await URLSession.shared.data(from: url)
        return (resp as? HTTPURLResponse)?.statusCode == 200
    }

    private var encoder: JSONEncoder { JSONEncoder() }
    private var decoder: JSONDecoder { JSONDecoder() }
}
