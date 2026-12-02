import Foundation
import AppKit
import SwiftUI

@MainActor
final class Notifier {
    static let shared = Notifier()
    private var panels: [NotificationPanel] = []

    private let panelWidth: CGFloat = 360
    private let margin: CGFloat = 16
    private let spacing: CGFloat = 8

    func fire(title: String, body: String, sound: String?, persist: Bool = false) {
        playSound(sound)
        guard NSScreen.main != nil else { return }

        let panel = NotificationPanel.makeNotification()
        let bannerView = NotificationBannerView(
            title: title,
            message: body,
            persist: persist
        ) { [weak panel] in
            panel?.animateDismiss()
        }

        let hosting = NSHostingView(rootView: bannerView)
        panel.contentView = hosting
        panel.setContentSize(hosting.fittingSize)

        panel.onRemove = { [weak self] p in
            Task { @MainActor in
                self?.remove(p)
            }
        }

        panels.insert(panel, at: 0)
        positionPanels()

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.3
            panel.animator().alphaValue = 1
        }

        if !persist {
            panel.scheduleAutoDismiss(after: 10)
        }
    }

    private func remove(_ panel: NotificationPanel) {
        panels.removeAll { $0 === panel }
        panel.orderOut(nil)
        positionPanels()
    }

    private func positionPanels() {
        guard let screen = NSScreen.main else { return }
        let frame = screen.visibleFrame
        // Each panel carries transparent padding above and left of the banner for the
        // close button, so offset by it to keep the visible banner where it was.
        let overhang = NotificationBannerView.closeOverhang
        var y = frame.maxY - margin + overhang
        for panel in panels {
            y -= panel.frame.height
            panel.setFrameOrigin(NSPoint(x: frame.maxX - panelWidth - overhang - margin, y: y))
            y -= spacing - overhang
        }
    }

    private func playSound(_ name: String?) {
        if let name, !name.isEmpty {
            NSSound(named: NSSound.Name(name))?.play()
        } else {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }
    }
}
