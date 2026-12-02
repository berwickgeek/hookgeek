import SwiftUI

/// Shared inspector used by ActivityView (inline detail pane) and DetailView
/// (sheet when tapping a recent payload row).
struct PayloadInspector: View {
    @EnvironmentObject var state: AppState
    let payload: Payload
    var inSheet: Bool = false
    var onDismiss: (() -> Void)? = nil

    @State private var refireFeedback: (text: String, ok: Bool)?
    @State private var feedbackTask: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                eventCard
                headersCard
                if let q = payload.query, !q.isEmpty { queryCard(q) }
                bodyCard
            }
            .padding(24)
        }
        .frame(minWidth: inSheet ? 560 : nil, minHeight: inSheet ? 520 : nil)
    }

    private var eventCard: some View {
        Card("Event") {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(payload.listenerName ?? "(unknown)").font(.headline)
                    Text(payload.receivedAt)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StatusPill(label: payload.method, tint: .blue)
                if payload.deliveredAt == nil {
                    StatusPill(label: "pending", tint: .orange)
                } else {
                    StatusPill(label: "delivered", tint: .green)
                }
            }

            HStack(spacing: 8) {
                Button {
                    Task { await refire() }
                } label: {
                    Label("Refire notification", systemImage: "bell.and.waveform.fill")
                }
                .buttonStyle(.borderedProminent)

                if let fb = refireFeedback {
                    Label(fb.text, systemImage: fb.ok ? "checkmark.circle.fill" : "line.3.horizontal.decrease.circle.fill")
                        .font(.caption)
                        .foregroundStyle(fb.ok ? Color.green : Color.orange)
                        .transition(.opacity)
                }

                if let lid = payload.listenerId {
                    Button {
                        onDismiss?()
                        state.sidebarSelection = .listener(lid)
                    } label: {
                        Label("Edit listener", systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                if inSheet {
                    Button("Close") { onDismiss?() }
                        .buttonStyle(.bordered)
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
    }

    private var headersCard: some View {
        Card("Headers") {
            if let h = payload.headers, !h.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(h.keys.sorted(), id: \.self) { k in
                        keyValueRow(k, Template.stringify(h[k]?.value))
                    }
                }
            } else {
                Text("No headers").font(.caption).foregroundStyle(.tertiary)
            }
        }
    }

    private func queryCard(_ q: [String: AnyCodable]) -> some View {
        Card("Query") {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(q.keys.sorted(), id: \.self) { k in
                    keyValueRow(k, Template.stringify(q[k]?.value))
                }
            }
        }
    }

    private func keyValueRow(_ k: String, _ v: String) -> some View {
        HStack(alignment: .top) {
            Text(k)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 160, alignment: .leading)
            Text(v)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var bodyCard: some View {
        Card("Body") {
            Text(prettyBody)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var prettyBody: String {
        if let body = payload.body?.value,
           let data = try? JSONSerialization.data(withJSONObject: body, options: [.prettyPrinted, .sortedKeys]),
           let s = String(data: data, encoding: .utf8) {
            return s
        }
        return payload.rawBody ?? "(empty)"
    }

    private func refire() async {
        let result = await state.refire(payload)
        let feedback: (text: String, ok: Bool)
        switch result {
        case .fired:      feedback = ("Notification fired", true)
        case .filtered:   feedback = ("Filtered out — didn't match the listener's filter", false)
        case .noListener: feedback = ("Listener no longer exists", false)
        }
        feedbackTask?.cancel()
        withAnimation { refireFeedback = feedback }
        feedbackTask = Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation { refireFeedback = nil }
        }
    }
}
