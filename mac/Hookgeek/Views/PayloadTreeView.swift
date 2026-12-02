import SwiftUI

struct PayloadTreeView: View {
    let payload: Payload
    var onAddToTitle: (String) -> Void
    var onAddToBody: (String) -> Void

    var rows: [PayloadFlattener.Row] {
        var ctx: [String: Any] = [:]
        if let h = payload.headers { ctx["headers"] = h.mapValues { $0.value } }
        if let q = payload.query { ctx["query"] = q.mapValues { $0.value } }
        if let b = payload.body { ctx["body"] = b.value }
        var out: [PayloadFlattener.Row] = []
        PayloadFlattener.flatten(ctx, into: &out)
        return out
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 1) {
                ForEach(rows) { row in
                    PayloadRow(
                        row: row,
                        onAddToTitle: onAddToTitle,
                        onAddToBody: onAddToBody
                    )
                }
            }
            .padding(.vertical, 4)
        }
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct PayloadRow: View {
    let row: PayloadFlattener.Row
    let onAddToTitle: (String) -> Void
    let onAddToBody: (String) -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 6) {
            Spacer().frame(width: CGFloat(row.depth * 12))
            if row.isContainer {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .frame(width: 10)
            } else {
                Spacer().frame(width: 10)
            }
            Text(row.key)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(row.displayValue)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            if !row.isContainer {
                actionButtons
                    .opacity(isHovered ? 1.0 : 0.55)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(isHovered ? Color.accentColor.opacity(0.08) : .clear)
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    private var actionButtons: some View {
        HStack(spacing: 4) {
            actionButton(label: "Title", systemImage: "t.square") {
                onAddToTitle(row.path)
            }
            actionButton(label: "Body", systemImage: "b.square") {
                onAddToBody(row.path)
            }
        }
    }

    private func actionButton(label: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .medium))
                Text(label)
                    .font(.caption2.weight(.medium))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.accentColor.opacity(0.12), in: Capsule())
            .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .help("Map to " + label)
    }
}
