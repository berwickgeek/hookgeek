import SwiftUI

struct MainWindow: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 340)
        } detail: {
            DetailPane()
                .frame(minWidth: 480)
        }
        .navigationTitle("hookgeek")
        .onAppear {
            // Nothing configured yet: send the user straight to Preferences
            // instead of an empty activity feed with no explanation.
            if !state.signedIn && state.sidebarSelection == nil {
                state.sidebarSelection = .preferences
            }
        }
    }
}

private struct DetailPane: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            switch state.sidebarSelection {
            case .activity:
                ActivityView()
            case .listener(let id):
                DetailView(listenerId: id)
            case .newListener:
                WizardView()
            case .preferences:
                PreferencesView()
            case .none:
                EmptyDetail()
            }
        }
    }
}

private struct EmptyDetail: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray.and.arrow.down")
                .font(.system(size: 56))
                .foregroundStyle(.tertiary)
            Text(state.listeners.isEmpty ? "No listeners yet" : "Select a listener from the sidebar")
                .font(.title3)
                .foregroundStyle(.secondary)
            if state.listeners.isEmpty {
                Text("A listener turns a public hook URL into a Mac notification.\nCreate one, point a webhook at it, and you're done.")
                    .multilineTextAlignment(.center)
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                Button {
                    state.sidebarSelection = .newListener
                } label: {
                    Label("Create first listener", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}
