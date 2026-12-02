import SwiftUI

struct Sidebar: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        List(selection: Binding(
            get: { state.sidebarSelection },
            set: { state.sidebarSelection = $0 }
        )) {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "waveform")
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 18)
                    Text("Activity")
                    Spacer(minLength: 4)
                    if !state.activity.isEmpty {
                        Text("\(state.activity.count)")
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                }
                .contentShape(Rectangle())
                .tag(SidebarSelection.activity)
            }

            Section("Listeners") {
                if state.listeners.isEmpty {
                    Text("None yet")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                ForEach(state.listeners) { listener in
                    listenerRow(listener)
                        .tag(SidebarSelection.listener(listener.id))
                }
            }
        }
        .listStyle(.sidebar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    state.sidebarSelection = .newListener
                } label: {
                    Label("New listener", systemImage: "plus")
                }
                .help("New listener (⌘N)")
            }
        }
        .safeAreaInset(edge: .bottom) {
            footer
        }
    }

    private func listenerRow(_ l: Listener) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(l.isEnabled ? Color.green.opacity(0.18) : Color.secondary.opacity(0.15))
                    .frame(width: 18, height: 18)
                Circle()
                    .fill(l.isEnabled ? Color.green : Color.secondary)
                    .frame(width: 6, height: 6)
            }
            Text(l.name).lineLimit(1)
            Spacer(minLength: 4)
            if let n = l.undeliveredCount, n > 0 {
                Text("\(n)")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Color.accentColor.opacity(0.15), in: Capsule())
            }
        }
        .padding(.vertical, 1)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                Button {
                    state.paused.toggle()
                } label: {
                    Image(systemName: state.paused ? "play.fill" : "pause.fill")
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.borderless)
                .help(state.paused ? "Resume notifications" : "Pause notifications")

                Circle()
                    .fill(state.connected ? Color.green : Color.red)
                    .frame(width: 7, height: 7)
                Text(state.connected ? "Connected" : "Offline")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    state.sidebarSelection = .preferences
                } label: {
                    Image(systemName: "gearshape")
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.borderless)
                .help("Preferences")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.thinMaterial)
        }
    }
}
