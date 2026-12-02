import Foundation
import ServiceManagement

/// Thin wrapper around `SMAppService.mainApp` for managing the
/// "Open at login" toggle. Requires macOS 13+.
enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static var statusDescription: String {
        switch SMAppService.mainApp.status {
        case .enabled:           return "Opens automatically at login"
        case .notRegistered:     return "Not set to open at login"
        case .requiresApproval:  return "Pending approval — open System Settings → General → Login Items"
        case .notFound:          return "Login item registration unavailable"
        @unknown default:        return "Unknown"
        }
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Error? {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return nil
        } catch {
            return error
        }
    }
}
