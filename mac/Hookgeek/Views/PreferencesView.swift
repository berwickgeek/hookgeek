import SwiftUI

struct PreferencesView: View {
    @EnvironmentObject var state: AppState

    @State private var serviceURL: String = AppSettings.serviceURL
    @State private var apiToken: String = AppSettings.apiToken
    @State private var pollSeconds: Int = max(1, AppSettings.pollIntervalMs / 1000)
    @State private var revealToken = false
    @State private var openAtLogin: Bool = LoginItem.isEnabled
    @State private var loginItemError: String?

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader("Preferences",
                         subtitle: "Connection and polling settings.")
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    serviceCard
                    behaviourCard
                    statusCard
                    HStack {
                        Spacer()
                        Button("Revert") { revert() }
                            .buttonStyle(.bordered)
                        Button("Save & Connect") { save() }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction)
                            .disabled(!hasChanges || state.connecting)
                    }
                }
                .padding(24)
            }
        }
    }

    private var serviceCard: some View {
        Card("Service") {
            VStack(alignment: .leading, spacing: 12) {
                field("Service URL", text: $serviceURL,
                      placeholder: "http://localhost:3100")
                VStack(alignment: .leading, spacing: 4) {
                    Text("API key").font(.callout.weight(.medium))
                    HStack {
                        Group {
                            if revealToken {
                                TextField("", text: $apiToken)
                            } else {
                                SecureField("", text: $apiToken)
                            }
                        }
                        .textFieldStyle(.filled)
                        Button(revealToken ? "Hide" : "Reveal") { revealToken.toggle() }
                            .buttonStyle(.bordered)
                    }
                    Text("The service's ADMIN_API_TOKEN, or a key minted with `npm run create-key`. Stored in your Keychain.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                HStack {
                    if state.signedIn {
                        StatusPill(label: state.accountEmail ?? "Connected", tint: .green)
                        Spacer()
                        Button("Disconnect") { state.disconnect() }
                            .buttonStyle(.bordered)
                    } else {
                        StatusPill(label: "Not connected", tint: .secondary)
                        Spacer()
                    }
                    if state.connecting {
                        ProgressView().controlSize(.small)
                    }
                }
            }
        }
    }

    private var behaviourCard: some View {
        Card("Behaviour") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Poll interval").font(.callout.weight(.medium))
                    Spacer()
                    Stepper(value: $pollSeconds, in: 1...60) {
                        Text("\(pollSeconds) second\(pollSeconds == 1 ? "" : "s")")
                            .font(.callout.monospacedDigit())
                            .frame(minWidth: 80, alignment: .trailing)
                    }
                }

                Divider()

                Toggle(isOn: Binding(
                    get: { openAtLogin },
                    set: { toggleLoginItem($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Open at login").font(.callout.weight(.medium))
                        Text(LoginItem.statusDescription)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .toggleStyle(.switch)

                if let err = loginItemError {
                    Text(err).font(.caption).foregroundStyle(.red)
                }
            }
        }
    }

    private func toggleLoginItem(_ enabled: Bool) {
        loginItemError = nil
        if let err = LoginItem.setEnabled(enabled) {
            loginItemError = err.localizedDescription
        }
        openAtLogin = LoginItem.isEnabled
    }

    private var statusCard: some View {
        Card("Status") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(state.connected ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text(state.connected ? "Connected" : "Offline")
                        .font(.callout.weight(.medium))
                    if let t = state.lastPollAt {
                        Text("· last poll \(Int(Date().timeIntervalSince(t)))s ago")
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                    }
                }
                if let err = state.lastError {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func field(_ title: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.callout.weight(.medium))
            TextField(placeholder, text: text).textFieldStyle(.filled)
        }
    }

    private var hasChanges: Bool {
        serviceURL != AppSettings.serviceURL
            || apiToken != AppSettings.apiToken
            || pollSeconds * 1000 != AppSettings.pollIntervalMs
    }

    private func revert() {
        serviceURL = AppSettings.serviceURL
        apiToken = AppSettings.apiToken
        pollSeconds = max(1, AppSettings.pollIntervalMs / 1000)
    }

    private func save() {
        AppSettings.serviceURL = serviceURL
        AppSettings.apiToken = apiToken
        AppSettings.pollIntervalMs = pollSeconds * 1000
        Task { await state.connect() }
    }
}
