import SwiftUI
import AppKit

struct MenuBarPopover: View {
    @EnvironmentObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if !state.signedIn {
            notConnected
        } else {
            menu
        }
    }

    /// Nothing polls until a server URL + API key are saved in Preferences. This
    /// is also the only way in from the menu bar: the app is an LSUIElement and
    /// the main window may not be open at launch, which would otherwise leave a
    /// menu-bar icon that does nothing and says nothing.
    private var notConnected: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Not connected")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.top, 6)
            Text("Set a server URL and API key in Preferences to start receiving notifications.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            Divider().padding(.vertical, 4)
            MenuRow(icon: "gearshape", title: "Preferences\u{2026}") {
                openMainWindow()
                state.sidebarSelection = .preferences
            }
            Divider().padding(.vertical, 4)
            MenuRow(icon: nil, title: "Quit hookgeek", shortcut: "\u{2318}Q") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(6)
        .frame(width: 300)
    }

    private var menu: some View {
        VStack(spacing: 0) {
            statusRow
            Divider().padding(.vertical, 4)

            MenuRow(icon: "plus", title: "New listener…", shortcut: "⌘N") {
                openMainWindow()
                state.sidebarSelection = .newListener
            }
            MenuRow(
                icon: state.paused ? "play.fill" : "pause.fill",
                title: state.paused ? "Resume notifications" : "Pause notifications"
            ) {
                state.paused.toggle()
            }

            if !state.listeners.isEmpty {
                Divider().padding(.vertical, 4)
                ForEach(state.listeners) { l in
                    MenuRow(
                        leading: AnyView(listenerDot(l)),
                        title: l.name,
                        trailing: badge(l.undeliveredCount),
                        chevron: true
                    ) {
                        openMainWindow()
                        state.sidebarSelection = .listener(l.id)
                    }
                }
            }

            if !state.recentBanner.isEmpty {
                Divider().padding(.vertical, 4)
                ForEach(state.recentBanner.prefix(5)) { e in
                    RecentRow(event: e) {
                        openMainWindow()
                        state.sidebarSelection = .activity
                    }
                }
            }

            Divider().padding(.vertical, 4)
            MenuRow(icon: "rectangle.stack", title: "Open dashboard…") {
                openMainWindow()
                // Show the activity feed unless a listener is already selected;
                // never leave the window parked on Preferences.
                switch state.sidebarSelection {
                case .listener: break
                default: state.sidebarSelection = .activity
                }
            }
            MenuRow(icon: "gearshape", title: "Preferences…", shortcut: "⌘,") {
                openMainWindow()
                state.sidebarSelection = .preferences
            }

            Divider().padding(.vertical, 4)
            MenuRow(icon: nil, title: "Quit hookgeek", shortcut: "⌘Q") {
                NSApplication.shared.terminate(nil)
            }

            Text("Version \(AppVersion.display)")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
        }
        .padding(6)
        .frame(width: 300)
    }

    // MARK: - Header

    private var statusRow: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(state.connected ? (state.paused ? Color.orange : Color.green) : Color.secondary)
                .frame(width: 7, height: 7)
            Text(statusText)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    private var statusText: String {
        if !state.connected { return "Offline" }
        if state.paused { return "Paused" }
        let n = state.listeners.count
        return "\(n) listener\(n == 1 ? "" : "s") · online"
    }

    // MARK: - Helpers

    private func listenerDot(_ l: Listener) -> some View {
        Circle()
            .fill(l.isEnabled ? Color.green : Color.secondary)
            .frame(width: 7, height: 7)
            .frame(width: 16, height: 16)
    }

    private func badge(_ n: Int?) -> AnyView? {
        guard let n, n > 0 else { return nil }
        return AnyView(
            Text("\(n)")
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Color.primary.opacity(0.08), in: Capsule())
        )
    }

    private func openMainWindow() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}

// MARK: - Menu row

private struct MenuRow: View {
    var icon: String?
    var leading: AnyView?
    let title: String
    var trailing: AnyView?
    var shortcut: String?
    var chevron: Bool = false
    let action: () -> Void

    @State private var isHovered = false

    init(icon: String? = nil,
         leading: AnyView? = nil,
         title: String,
         trailing: AnyView? = nil,
         shortcut: String? = nil,
         chevron: Bool = false,
         action: @escaping () -> Void) {
        self.icon = icon
        self.leading = leading
        self.title = title
        self.trailing = trailing
        self.shortcut = shortcut
        self.chevron = chevron
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let leading {
                    leading
                } else if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 13))
                        .frame(width: 16, height: 16)
                        .foregroundStyle(.primary)
                } else {
                    Spacer().frame(width: 16)
                }
                Text(title)
                    .font(.system(size: 13))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let trailing { trailing }
                if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovered ? Color.accentColor.opacity(0.15) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Recent banner row (with little glyph)

private struct RecentRow: View {
    let event: AppState.BannerEvent
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.accentColor.opacity(0.18))
                        .frame(width: 16, height: 16)
                    Image(systemName: "bell.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(Color.accentColor)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(event.listenerName)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    Text(event.title.isEmpty ? event.body : event.title)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(RelativeTime.short(from: event.at))
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovered ? Color.accentColor.opacity(0.15) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
