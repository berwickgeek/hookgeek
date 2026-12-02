import SwiftUI

struct ActivityView: View {
    @EnvironmentObject var state: AppState
    @State private var selectedId: String?

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader("Activity",
                         subtitle: "All inbound webhooks across every listener.") {
                Label("\(state.activity.count)", systemImage: "tray.full")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Divider()
            VSplitView {
                eventList
                    .frame(minHeight: 160, idealHeight: 220, maxHeight: 320)
                eventDetail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: state.activity.first?.id) {
            if selectedId == nil { selectedId = state.activity.first?.id }
        }
    }

    private var eventList: some View {
        Group {
            if state.activity.isEmpty {
                emptyState
            } else {
                List(state.activity, selection: $selectedId) { p in
                    eventRow(p).tag(p.id)
                }
                .listStyle(.inset(alternatesRowBackgrounds: false))
            }
        }
    }

    private func eventRow(_ p: Payload) -> some View {
        HStack(spacing: 10) {
            statusGlyph(for: p)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(p.listenerName ?? "(unknown listener)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(RelativeTime.shortISO(p.receivedAt))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Text(summary(for: p))
                    .font(.system(.caption, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func statusGlyph(for p: Payload) -> some View {
        let (sym, color): (String, Color) = {
            if p.deliveredAt == nil { return ("circle.dotted",       .orange) }
            return ("checkmark.circle.fill", .green)
        }()
        return Image(systemName: sym)
            .foregroundStyle(color)
            .font(.system(size: 14))
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text("No events yet").font(.headline).foregroundStyle(.secondary)
            Text("Webhooks delivered to any listener will appear here.")
                .font(.callout).foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    @ViewBuilder
    private var eventDetail: some View {
        if let id = selectedId,
           let payload = state.activity.first(where: { $0.id == id }) {
            PayloadInspector(payload: payload)
        } else {
            VStack(spacing: 10) {
                Image(systemName: "rectangle.and.text.magnifyingglass")
                    .font(.system(size: 36))
                    .foregroundStyle(.tertiary)
                Text("Select an event to inspect the raw payload")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func summary(for p: Payload) -> String {
        if let body = p.body?.value {
            return Template.stringify(body).replacingOccurrences(of: "\n", with: " ")
        }
        if let raw = p.rawBody, !raw.isEmpty { return raw }
        return p.method
    }
}
