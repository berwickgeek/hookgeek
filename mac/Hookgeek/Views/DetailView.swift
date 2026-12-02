import SwiftUI

struct DetailView: View {
    @EnvironmentObject var state: AppState
    let listenerId: String

    @State private var workingName: String = ""
    @State private var workingTitle: String = ""
    @State private var workingBody: String = ""
    @State private var workingFilter: String = ""
    @State private var workingSound: String = "Glass"
    @State private var workingPersist: Bool = false
    @State private var isEnabled: Bool = true
    @State private var recent: [Payload] = []
    @State private var didLoad = false
    @State private var inspectingPayload: Payload?
    @State private var templateSourceId: String?

    var listener: Listener? { state.listeners.first { $0.id == listenerId } }

    /// The payload whose tree feeds the click-to-insert builder. Defaults to
    /// the most recent inbound payload; the user can pick a different one.
    var templateSource: Payload? {
        if let id = templateSourceId, let p = recent.first(where: { $0.id == id }) { return p }
        return recent.first
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                if let l = listener {
                    VStack(alignment: .leading, spacing: 16) {
                        endpointCard(for: l)
                        templateCard
                        payloadBuilderCard
                        recentCard
                        actionsRow(for: l)
                    }
                    .padding(24)
                } else {
                    Text("Listener not found")
                        .foregroundStyle(.secondary)
                        .padding(40)
                }
            }
        }
        .task(id: listenerId) {
            didLoad = false
            load()
        }
        .sheet(item: $inspectingPayload) { p in
            PayloadInspector(payload: p, inSheet: true) {
                inspectingPayload = nil
            }
            .environmentObject(state)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                TextField("Listener name", text: $workingName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .semibold))
                if hasChanges {
                    Text("Unsaved changes")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
            }
            Spacer()
            Toggle(isOn: $isEnabled) {
                Text(isEnabled ? "Enabled" : "Disabled")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 16)
    }

    private var hasChanges: Bool {
        guard let l = listener else { return false }
        return workingName != l.name
            || workingTitle != (l.notificationConfig.title ?? "")
            || workingBody != (l.notificationConfig.body ?? "")
            || workingFilter != (l.notificationConfig.filter ?? "")
            || workingSound != (l.notificationConfig.sound ?? "Glass")
            || workingPersist != (l.notificationConfig.persist ?? false)
            || isEnabled != l.isEnabled
    }

    private func endpointCard(for l: Listener) -> some View {
        Card("Endpoint") {
            HStack(spacing: 8) {
                Text(AppSettings.serviceURL + l.hookPath)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(AppSettings.serviceURL + l.hookPath, forType: .string)
                } label: { Image(systemName: "doc.on.doc") }
                    .buttonStyle(.bordered)
                    .help("Copy URL")
            }
            Text("Anyone with this URL can post to it.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    private var templateCard: some View {
        Card("Notification") {
            VStack(alignment: .leading, spacing: 12) {
                fieldLabel("Title", binding: $workingTitle)
                fieldLabel("Body", binding: $workingBody, multiline: true)
                fieldLabel("Filter", binding: $workingFilter,
                           placeholder: "$.body.action  (empty = match all)",
                           hint: "JSONPath expression. Payload only fires when this resolves to a non-empty value.")

                HStack(spacing: 12) {
                    Text("Sound")
                        .font(.callout.weight(.medium))
                        .frame(width: 60, alignment: .leading)
                    Picker("", selection: $workingSound) {
                        ForEach(["Glass", "Funk", "Pop", "Submarine", "Ping", "Hero", "Sosumi", "Bottle"], id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 160)
                    Spacer()
                }

                HStack(spacing: 12) {
                    Text("Persist")
                        .font(.callout.weight(.medium))
                        .frame(width: 60, alignment: .leading)
                    Toggle("Stay on screen until dismissed", isOn: $workingPersist)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    Spacer()
                    Button { testFire() } label: {
                        Label("Test fire", systemImage: "bell.and.waveform.fill")
                    }
                    .buttonStyle(.bordered)
                }

                BannerPreview(
                    title: previewTitle,
                    message: previewBody,
                    appName: "hookgeek",
                    timeLabel: "now"
                )
                .padding(.top, 4)
            }
        }
    }

    private var recentCard: some View {
        Card("Recent payloads") {
            if recent.isEmpty {
                Text("No payloads received yet")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(recent) { p in
                        Button {
                            inspectingPayload = p
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: p.deliveredAt == nil
                                      ? "circle.dotted" : "checkmark.circle.fill")
                                    .foregroundStyle(p.deliveredAt == nil
                                                     ? Color.orange : Color.green)
                                Text(p.method).font(.caption.monospaced())
                                Text(shortBody(p))
                                    .font(.system(.caption, design: .monospaced))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer()
                                Text(RelativeTime.shortISO(p.receivedAt))
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .background(Color.clear)
                        .onHover { hovering in
                            // Subtle hover affordance via background color is tricky;
                            // rely on cursor change instead.
                            if hovering { NSCursor.pointingHand.push() }
                            else { NSCursor.pop() }
                        }
                    }
                }
            }
        }
    }

    private func actionsRow(for l: Listener) -> some View {
        HStack {
            Button(role: .destructive) {
                Task {
                    await state.deleteListener(l.id)
                    state.sidebarSelection = nil
                }
            } label: { Label("Delete listener", systemImage: "trash") }
                .buttonStyle(.bordered)

            Spacer()

            if hasChanges {
                Button("Revert") {
                    didLoad = false
                    load()
                }
                .buttonStyle(.bordered)
            }

            Button("Save changes") { Task { await save(l) } }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("s")
                .disabled(!hasChanges)
        }
        .padding(.top, 4)
    }

    private func fieldLabel(_ title: String, binding: Binding<String>,
                            placeholder: String = "", hint: String? = nil,
                            multiline: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.callout.weight(.medium))
            Group {
                if multiline {
                    TextField(placeholder, text: binding, axis: .vertical)
                        .lineLimit(1...4)
                } else {
                    TextField(placeholder, text: binding)
                }
            }
            .textFieldStyle(.filled)
            if let hint {
                Text(hint).font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }

    private var payloadBuilderCard: some View {
        Card("Build from payload") {
            if let source = templateSource {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("Hover any value, then click ")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        + Text("Title").font(.caption.weight(.semibold)).foregroundStyle(Color.accentColor)
                        + Text(" or ").font(.caption).foregroundStyle(.secondary)
                        + Text("Body").font(.caption.weight(.semibold)).foregroundStyle(Color.accentColor)
                        + Text(" to map it into the notification field above.").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        if recent.count > 1 {
                            Menu {
                                ForEach(recent) { p in
                                    Button {
                                        templateSourceId = p.id
                                    } label: {
                                        Label(RelativeTime.shortISO(p.receivedAt) + " · " + shortBody(p),
                                              systemImage: p.id == source.id ? "checkmark" : "")
                                    }
                                }
                            } label: {
                                Label("From: " + RelativeTime.shortISO(source.receivedAt),
                                      systemImage: "clock.arrow.circlepath")
                                    .font(.caption)
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                        }
                    }
                    PayloadTreeView(
                        payload: source,
                        onAddToTitle: { mapToTitle($0) },
                        onAddToBody: { mapToBody($0) }
                    )
                    .frame(minHeight: 180, maxHeight: 280)
                }
            } else {
                Text("No payloads captured yet. Send one to this endpoint and the tree will appear here.")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    /// Replace the title if empty/default, otherwise append. Same for body.
    private func mapToTitle(_ path: String) {
        workingTitle = combineTemplate(existing: workingTitle, path: path)
    }
    private func mapToBody(_ path: String) {
        workingBody = combineTemplate(existing: workingBody, path: path)
    }
    private func combineTemplate(existing: String, path: String) -> String {
        let token = "{{\(path)}}"
        let trimmed = existing.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return token }
        if trimmed == "{{listener_name}}" || trimmed == "{{raw_body}}" { return token }
        if existing.hasSuffix(" ") { return existing + token }
        return existing + " " + token
    }

    private var previewTitle: String {
        let ctx = previewContext()
        return Template.render(workingTitle.isEmpty ? "{{listener_name}}" : workingTitle, context: ctx)
    }

    private var previewBody: String {
        let ctx = previewContext()
        return Template.render(workingBody.isEmpty ? "{{raw_body}}" : workingBody, context: ctx)
    }

    private func previewContext() -> [String: Any] {
        if let p = recent.first { return state.payloadContext(for: p) }
        return ["listener_name": workingName]
    }

    private func load() {
        guard let l = listener else { return }
        if !didLoad {
            workingName = l.name
            workingTitle = l.notificationConfig.title ?? ""
            workingBody = l.notificationConfig.body ?? ""
            workingFilter = l.notificationConfig.filter ?? ""
            workingSound = l.notificationConfig.sound ?? "Glass"
            workingPersist = l.notificationConfig.persist ?? false
            isEnabled = l.isEnabled
            didLoad = true
        }
        Task { recent = await state.recentPayloads(listenerId: l.id, limit: 10) }
    }

    private func save(_ l: Listener) async {
        let cfg = NotificationConfig(
            title: workingTitle.isEmpty ? nil : workingTitle,
            body: workingBody.isEmpty ? nil : workingBody,
            filter: workingFilter.isEmpty ? nil : workingFilter,
            sound: workingSound,
            persist: workingPersist ? true : nil
        )
        _ = await state.updateListener(l.id, name: workingName, config: cfg, isEnabled: isEnabled)
    }

    private func testFire() {
        let ctx = previewContext()
        let t = Template.render(workingTitle, context: ctx)
        let b = Template.render(workingBody, context: ctx)
        Notifier.shared.fire(title: t, body: b, sound: workingSound, persist: workingPersist)
    }

    private func shortBody(_ p: Payload) -> String {
        if let s = p.rawBody, !s.isEmpty { return s }
        if let b = p.body { return Template.stringify(b.value).prefix(80).description }
        return ""
    }
}
