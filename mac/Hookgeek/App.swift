import SwiftUI

@main
struct HookgeekApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        Window("hookgeek", id: "main") {
            MainWindow()
                .environmentObject(state)
                .frame(minWidth: 760, minHeight: 480)
                .task { state.start() }
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 960, height: 640)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Listener") { state.sidebarSelection = .newListener }
                    .keyboardShortcut("n")
            }
        }

        MenuBarExtra {
            MenuBarPopover()
                .environmentObject(state)
                .frame(width: 300)
        } label: {
            Image(iconName)
                .opacity(state.connected ? 1 : 0.45)
        }
        .menuBarExtraStyle(.window)
    }

    /// Template assets rendered from icon/menubar*.svg. The filled-eye hook means
    /// polling; the open-eye hook means idle, dimmed further when disconnected.
    private var iconName: String {
        (state.connected && !state.paused) ? "MenuBarIconActive" : "MenuBarIcon"
    }
}
