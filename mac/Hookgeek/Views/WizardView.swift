import SwiftUI

struct WizardView: View {
    @EnvironmentObject var state: AppState

    enum Step { case nameAndURL, waiting, build, manualBuild }
    enum FocusField { case title, body, filter }

    @State private var step: Step = .nameAndURL
    @State private var name: String = "New listener"
    @State private var createdListener: Listener?
    @State private var capturedPayload: Payload?
    @State private var pollTask: Task<Void, Never>?
    @State private var titleTemplate: String = "{{listener_name}}: {{body.event}}"
    @State private var bodyTemplate: String = "{{body.message}}"
    @State private var filter: String = ""
    @State private var sound: String = "Glass"
    @State private var focused: FocusField? = .title
    @State private var suggesting = false

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(stepTitle, subtitle: stepSubtitle) {
                if createdListener != nil {
                    Button(role: .destructive) { discard() } label: {
                        Label("Discard", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            stepIndicator
                .padding(.horizontal, 24)
                .padding(.bottom, 14)
            Divider()
            ScrollView {
                Group {
                    switch step {
                    case .nameAndURL: nameAndURLStep
                    case .waiting:    waitingStep
                    case .build:      buildStep(payload: capturedPayload)
                    case .manualBuild: buildStep(payload: nil)
                    }
                }
                .padding(24)
            }
        }
        .onDisappear { pollTask?.cancel() }
    }

    private var stepTitle: String {
        switch step {
        case .nameAndURL:   return "New listener"
        case .waiting:      return "Waiting for first request"
        case .build:        return "Build notification"
        case .manualBuild:  return "Configure template"
        }
    }

    private var stepSubtitle: String? {
        switch step {
        case .nameAndURL:   return "Name it and grab the endpoint URL."
        case .waiting:      return "Send a real request — we'll capture the payload."
        case .build:        return "Click any value in the tree to insert it as a template token."
        case .manualBuild:  return "No captured payload — use generic placeholders."
        }
    }

    private var stepIndicator: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { idx in
                Capsule()
                    .fill(idx <= currentStepIndex ? Color.accentColor : Color.primary.opacity(0.12))
                    .frame(height: 3)
            }
        }
    }

    private var currentStepIndex: Int {
        switch step {
        case .nameAndURL: return 0
        case .waiting: return 1
        case .build, .manualBuild: return 2
        }
    }

    // MARK: - Step 1

    private var nameAndURLStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card("Name") {
                TextField("e.g. GitHub repo", text: $name)
                    .textFieldStyle(.filled)
            }

            if let l = createdListener {
                Card("Endpoint URL") {
                    HStack(spacing: 8) {
                        Text(hookURL(for: l))
                            .font(.system(.callout, design: .monospaced))
                            .textSelection(.enabled)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(hookURL(for: l), forType: .string)
                        } label: { Image(systemName: "doc.on.doc") }
                            .buttonStyle(.bordered)
                            .help("Copy URL")
                    }
                    Text("Anyone with this URL can post to it.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                HStack {
                    Button {
                        step = .waiting
                        startWaitingForFirstHit(listener: l)
                    } label: {
                        Label("Continue — wait for first request", systemImage: "arrow.right")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    Button("Skip — configure manually") { step = .manualBuild }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    Spacer()
                }
            } else {
                Button {
                    Task {
                        if let l = await state.createListener(name: name) {
                            createdListener = l
                        }
                    }
                } label: {
                    Label("Create listener", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    // MARK: - Step 2

    private var waitingStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card {
                VStack(spacing: 12) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 36))
                        .foregroundStyle(Color.accentColor)
                        .symbolEffect(.pulse, options: .repeating)
                    Text("Listening for first hit")
                        .font(.headline)
                    Text("Send a request to the endpoint and we'll capture the payload.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }

            if let l = createdListener {
                Card("Quick actions") {
                    HStack(spacing: 8) {
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(hookURL(for: l), forType: .string)
                        } label: { Label("Copy URL", systemImage: "doc.on.doc") }
                            .buttonStyle(.bordered)
                        Button {
                            let cmd = "curl -X POST \(hookURL(for: l)) -H 'Content-Type: application/json' -d '{\"hello\":\"world\"}'"
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(cmd, forType: .string)
                        } label: { Label("Copy curl example", systemImage: "terminal") }
                            .buttonStyle(.bordered)
                        Spacer()
                    }
                }
            }

            HStack {
                Button("Skip — configure manually") { step = .manualBuild }
                    .buttonStyle(.bordered)
                Spacer()
            }
        }
    }

    // MARK: - Step 3

    @ViewBuilder
    private func buildStep(payload: Payload?) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if let payload {
                Card("Captured payload") {
                    Text("Hover any value, then click ")
                        .font(.caption).foregroundStyle(.secondary)
                    + Text("Title").font(.caption.weight(.semibold)).foregroundStyle(Color.accentColor)
                    + Text(" or ").font(.caption).foregroundStyle(.secondary)
                    + Text("Body").font(.caption.weight(.semibold)).foregroundStyle(Color.accentColor)
                    + Text(" to map it into the notification.").font(.caption).foregroundStyle(.secondary)
                    PayloadTreeView(
                        payload: payload,
                        onAddToTitle: { mapToTitle($0) },
                        onAddToBody: { mapToBody($0) }
                    )
                    .frame(minHeight: 180, maxHeight: 260)
                }
            }

            if capturedPayload != nil {
                Button {
                    Task { await suggestWithAI() }
                } label: {
                    HStack(spacing: 6) {
                        if suggesting {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "wand.and.rays")
                        }
                        Text(suggesting ? "Thinking…" : "Suggest with AI")
                    }
                }
                .buttonStyle(.bordered)
                .disabled(suggesting)
                .help("Sends the captured payload to the service's /listeners/suggest-template route, which asks Claude to draft a title, body and filter. Only works if the service has ANTHROPIC_API_KEY set.")
            }

            Card("Template") {
                templateField("Title", binding: $titleTemplate, focus: .title)
                templateField("Body", binding: $bodyTemplate, focus: .body, multiline: true)
                templateField("Filter", binding: $filter, focus: .filter,
                              placeholder: "$.body.action  (empty = match all)")
                HStack(spacing: 12) {
                    Text("Sound").font(.callout.weight(.medium)).frame(width: 60, alignment: .leading)
                    Picker("", selection: $sound) {
                        ForEach(["Glass", "Funk", "Pop", "Submarine", "Ping", "Hero", "Sosumi", "Bottle"], id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 160)
                    Spacer()
                }
            }

            Card("Preview") {
                BannerPreview(
                    title: renderedTitle,
                    message: renderedBody,
                    appName: "hookgeek",
                    timeLabel: "now"
                )
            }

            HStack {
                Button { testFire() } label: {
                    Label("Test fire", systemImage: "bell.and.waveform.fill")
                }
                .buttonStyle(.bordered)
                Spacer()
                Button("Save listener") { Task { await save() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
    }

    private func templateField(_ label: String, binding: Binding<String>,
                               focus which: FocusField,
                               placeholder: String = "",
                               multiline: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.callout.weight(.medium))
            Group {
                if multiline {
                    TextField(placeholder, text: binding, axis: .vertical)
                        .lineLimit(1...4)
                } else {
                    TextField(placeholder, text: binding)
                }
            }
            .textFieldStyle(.filled)
            .onTapGesture { focused = which }
        }
    }

    private var renderedTitle: String {
        Template.render(titleTemplate, context: previewContext)
    }

    private var renderedBody: String {
        Template.render(bodyTemplate, context: previewContext)
    }

    private var previewContext: [String: Any] {
        capturedPayload.map { state.payloadContext(for: $0) }
            ?? ["listener_name": name,
                "body": ["event": "sample", "message": "(no payload yet)"]]
    }

    // MARK: - Actions

    private func startWaitingForFirstHit(listener: Listener) {
        let baseline = Date()
        pollTask?.cancel()
        pollTask = Task {
            while !Task.isCancelled {
                let recents = await state.recentPayloads(listenerId: listener.id, limit: 1)
                if let p = recents.first,
                   let received = ISO8601DateFormatter.lenient.date(from: p.receivedAt),
                   received > baseline {
                    capturedPayload = p
                    seedTemplatesFrom(payload: p)
                    step = .build
                    return
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func seedTemplatesFrom(payload: Payload) {
        let ctx = state.payloadContext(for: payload)
        if let body = ctx["body"] as? [String: Any] {
            if body["event"] != nil { titleTemplate = "{{listener_name}}: {{body.event}}" }
            else if body["action"] != nil { titleTemplate = "{{listener_name}}: {{body.action}}" }
            else { titleTemplate = "{{listener_name}}" }

            if body["message"] != nil { bodyTemplate = "{{body.message}}" }
            else if body["text"] != nil { bodyTemplate = "{{body.text}}" }
            else { bodyTemplate = "{{raw_body}}" }
        }
    }

    private func mapToTitle(_ path: String) {
        titleTemplate = combine(existing: titleTemplate, path: path)
    }
    private func mapToBody(_ path: String) {
        bodyTemplate = combine(existing: bodyTemplate, path: path)
    }
    private func combine(existing: String, path: String) -> String {
        let token = "{{\(path)}}"
        let trimmed = existing.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return token }
        if trimmed == "{{listener_name}}" || trimmed == "{{raw_body}}" { return token }
        if trimmed == "{{listener_name}}: {{body.event}}" || trimmed == "{{body.message}}" {
            return token
        }
        if existing.hasSuffix(" ") { return existing + token }
        return existing + " " + token
    }

    private func save() async {
        guard let l = createdListener else { return }
        let cfg = NotificationConfig(
            title: titleTemplate,
            body: bodyTemplate,
            filter: filter.isEmpty ? nil : filter,
            sound: sound,
            persist: nil
        )
        _ = await state.updateListener(l.id, config: cfg)
        await state.refreshListeners()
        state.sidebarSelection = .listener(l.id)
    }

    private func suggestWithAI() async {
        guard let p = capturedPayload else { return }
        suggesting = true
        defer { suggesting = false }
        if let s = await state.suggestTemplate(for: p) {
            titleTemplate = s.title
            bodyTemplate = s.body
            filter = s.filter ?? ""
        }
    }

    private func testFire() {
        let t = Template.render(titleTemplate, context: previewContext)
        let b = Template.render(bodyTemplate, context: previewContext)
        Notifier.shared.fire(title: t, body: b, sound: sound)
    }

    private func discard() {
        if let l = createdListener {
            Task { await state.deleteListener(l.id) }
        }
        pollTask?.cancel()
        state.sidebarSelection = nil
    }

    private func hookURL(for l: Listener) -> String {
        AppSettings.serviceURL + l.hookPath
    }
}

extension ISO8601DateFormatter {
    static let lenient: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
}
