import Foundation

struct NotificationConfig: Codable, Equatable {
    var title: String?
    var body: String?
    var filter: String?
    var sound: String?
    var persist: Bool?

    static let empty = NotificationConfig(title: nil, body: nil, filter: nil, sound: nil, persist: nil)
}

/// The account an API key resolves to, per `GET /listeners/me`.
struct Account: Codable, Equatable {
    let id: String
    let email: String
}

struct Listener: Codable, Identifiable, Equatable {
    let id: String
    let listenerToken: String
    var name: String
    var description: String?
    var isEnabled: Bool
    var notificationConfig: NotificationConfig
    let createdAt: String
    let updatedAt: String
    let undeliveredCount: Int?
    let totalReceived: Int?
    let hookPath: String

    enum CodingKeys: String, CodingKey {
        case id
        case listenerToken = "listener_token"
        case name
        case description
        case isEnabled = "is_enabled"
        case notificationConfig = "notification_config"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case undeliveredCount = "undelivered_count"
        case totalReceived = "total_received"
        case hookPath = "hook_path"
    }
}

struct Payload: Codable, Identifiable, Equatable {
    let id: String
    let listenerId: String?
    let listenerName: String?
    let listenerToken: String?
    let notificationConfig: NotificationConfig?
    let method: String
    let headers: [String: AnyCodable]?
    let query: [String: AnyCodable]?
    let body: AnyCodable?
    let rawBody: String?
    let receivedAt: String
    let deliveredAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case listenerId = "listener_id"
        case listenerName = "listener_name"
        case listenerToken = "listener_token"
        case notificationConfig = "notification_config"
        case method
        case headers
        case query
        case body
        case rawBody = "raw_body"
        case receivedAt = "received_at"
        case deliveredAt = "delivered_at"
    }
}

/// Type-erased JSON value that preserves arbitrary structure for templating + tree display.
struct AnyCodable: Codable, Equatable {
    let value: Any

    init(_ value: Any) { self.value = value }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { value = NSNull(); return }
        if let b = try? c.decode(Bool.self) { value = b; return }
        if let i = try? c.decode(Int.self) { value = i; return }
        if let d = try? c.decode(Double.self) { value = d; return }
        if let s = try? c.decode(String.self) { value = s; return }
        if let a = try? c.decode([AnyCodable].self) { value = a.map { $0.value }; return }
        if let o = try? c.decode([String: AnyCodable].self) {
            value = o.mapValues { $0.value }; return
        }
        value = NSNull()
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch value {
        case is NSNull: try c.encodeNil()
        case let b as Bool: try c.encode(b)
        case let i as Int: try c.encode(i)
        case let d as Double: try c.encode(d)
        case let s as String: try c.encode(s)
        case let a as [Any]: try c.encode(a.map { AnyCodable($0) })
        case let o as [String: Any]: try c.encode(o.mapValues { AnyCodable($0) })
        default: try c.encodeNil()
        }
    }

    static func == (l: AnyCodable, r: AnyCodable) -> Bool {
        String(describing: l.value) == String(describing: r.value)
    }
}
