import Foundation
import Combine
import AppKit

enum SidebarSelection: Hashable, Identifiable {
    case activity
    case listener(String)
    case newListener
    case preferences
    var id: Self { self }
}

@MainActor
final class AppState: ObservableObject {
    @Published var listeners: [Listener] = []
    @Published var activity: [Payload] = []
    @Published var recentBanner: [BannerEvent] = []
    @Published var paused = false
    @Published var lastError: String?
    @Published var connected = false
    @Published var lastPollAt: Date?
    @Published var sidebarSelection: SidebarSelection?

    @Published var signedIn = AppSettings.signedIn
    @Published var connecting = false
    @Published var accountEmail = AppSettings.accountEmail

    struct BannerEvent: Identifiable, Equatable {
        let id = UUID()
        let listenerName: String
        let title: String
        let body: String
        let at: Date
    }

    let client = ServiceClient()
    private var pollTask: Task<Void, Never>?
    private var started = false

    init() {
        // LSUIElement app: the main Window may never be shown, so we can't
        // rely on its `.task` to kick things off. Start at construction time.
        start()
    }

    func start() {
        guard !started else { return }
        started = true
        if signedIn { startPolling() }
    }

    // MARK: - Connection (server URL + API key)

    /// Validates the stored server URL + key against `GET /listeners/me` and,
    /// on success, starts polling. Call after Preferences saves a new key.
    func connect() async {
        guard !connecting else { return }
        connecting = true
        defer { connecting = false }
        do {
            let account = try await client.me()
            signedIn = true
            accountEmail = account.email
            AppSettings.accountEmail = account.email
            lastError = nil
            startPolling()
        } catch {
            signedIn = false
            lastError = error.localizedDescription
        }
    }

    func disconnect() {
        stopPolling()
        AppSettings.clearSession()
        signedIn = false
        accountEmail = nil
        listeners = []
        activity = []
        connected = false
    }

    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                let ms = max(500, AppSettings.pollIntervalMs)
                try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    private func tick() async {
        do {
            async let listenersF = client.listListeners()
            async let activityF  = client.recentAll(limit: 100)
            listeners = try await listenersF
            activity  = try await activityF
            connected = true
            lastError = nil
        } catch {
            connected = false
            lastError = error.localizedDescription
        }
        lastPollAt = Date()

        guard !paused else { return }
        do {
            let webhooks = try await client.poll(limit: 25)
            for w in webhooks {
                deliver(w)
                try? await client.markDelivered(id: w.id)
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func deliver(_ w: Payload) {
        let ctx = payloadContext(for: w)
        let cfg = w.notificationConfig ?? .empty
        if !JSONPathFilter.matches(cfg.filter, context: ctx) { return }
        let title = Template.render(cfg.title ?? "{{listener_name}}", context: ctx)
        let body  = Template.render(cfg.body  ?? "{{raw_body}}",     context: ctx)
        Notifier.shared.fire(title: title, body: body, sound: cfg.sound, persist: cfg.persist ?? false)
        let event = BannerEvent(
            listenerName: w.listenerName ?? "(unknown)",
            title: title,
            body: body,
            at: Date()
        )
        recentBanner.insert(event, at: 0)
        if recentBanner.count > 50 { recentBanner.removeLast(recentBanner.count - 50) }
    }

    // MARK: - listener actions used by views

    func refreshListeners() async {
        do { listeners = try await client.listListeners() } catch {
            lastError = error.localizedDescription
        }
    }

    func createListener(name: String) async -> Listener? {
        do {
            let l = try await client.createListener(name: name)
            listeners.insert(l, at: 0)
            return l
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    func updateListener(_ id: String, name: String? = nil, config: NotificationConfig? = nil, isEnabled: Bool? = nil) async -> Listener? {
        do {
            let l = try await client.updateListener(id: id, name: name, config: config, isEnabled: isEnabled)
            if let idx = listeners.firstIndex(where: { $0.id == id }) {
                listeners[idx] = l
            }
            return l
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    func deleteListener(_ id: String) async {
        do {
            try await client.deleteListener(id: id)
            listeners.removeAll { $0.id == id }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func recentPayloads(listenerId: String, limit: Int = 20) async -> [Payload] {
        (try? await client.recentPayloads(listenerId: listenerId, limit: limit)) ?? []
    }

    /// AI-suggest notification templates from a captured payload (backend → Claude,
    /// only when the service has ANTHROPIC_API_KEY configured).
    func suggestTemplate(for payload: Payload) async -> ServiceClient.TemplateSuggestion? {
        let ctx = payloadContext(for: payload)
        guard let data = try? JSONSerialization.data(withJSONObject: ctx) else { return nil }
        do {
            return try await client.suggestTemplate(sample: data)
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    func listener(id: String) -> Listener? {
        listeners.first { $0.id == id }
    }

    enum RefireResult {
        case fired
        case filtered          // payload didn't match the listener's filter
        case noListener        // listener was deleted / not loaded
    }

    /// Refire a captured payload through its listener's current config.
    @discardableResult
    func refire(_ p: Payload) async -> RefireResult {
        guard let listenerId = p.listenerId,
              let listener = listener(id: listenerId) else { return .noListener }
        var ctx = payloadContext(for: p)
        ctx["listener_name"] = listener.name
        let cfg = listener.notificationConfig
        guard JSONPathFilter.matches(cfg.filter, context: ctx) else { return .filtered }
        let title = Template.render(cfg.title ?? "{{listener_name}}", context: ctx)
        let body  = Template.render(cfg.body  ?? "{{raw_body}}",     context: ctx)
        Notifier.shared.fire(title: title, body: body, sound: cfg.sound, persist: cfg.persist ?? false)
        recentBanner.insert(BannerEvent(
            listenerName: listener.name,
            title: title,
            body: body,
            at: Date()
        ), at: 0)
        return .fired
    }

    /// Build the same context object the templates / filters consume.
    func payloadContext(for w: Payload) -> [String: Any] {
        var ctx: [String: Any] = [:]
        ctx["method"] = w.method
        ctx["listener_name"] = w.listenerName ?? ""
        if let h = w.headers { ctx["headers"] = h.mapValues { $0.value } }
        if let q = w.query { ctx["query"] = q.mapValues { $0.value } }
        if let b = w.body { ctx["body"] = b.value }
        ctx["raw_body"] = w.rawBody ?? ""
        return ctx
    }
}
