import AppKit
import SwiftUI

final class NotificationPanel: NSPanel {
    private var dismissWork: DispatchWorkItem?
    private var dismissing = false
    var onRemove: ((NotificationPanel) -> Void)?

    static func makeNotification() -> NotificationPanel {
        let panel = NotificationPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.level = .floating
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = false
        panel.appearance = NSAppearance(named: .aqua)
        return panel
    }

    func scheduleAutoDismiss(after seconds: TimeInterval) {
        let work = DispatchWorkItem { [weak self] in
            self?.animateDismiss()
        }
        dismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func animateDismiss() {
        dismissWork?.cancel()
        guard !dismissing else { return }
        dismissing = true
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            self.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self else { return }
            self.onRemove?(self)
        })
    }
}

struct NotificationBannerView: View {
    let title: String
    let message: String
    let persist: Bool
    let onDismiss: () -> Void

    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(
                        colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                        startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 32, height: 32)
                Image(systemName: "bell.fill")
                    .foregroundStyle(.white)
                    .font(.system(size: 14, weight: .semibold))
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("hookgeek").font(.caption.weight(.semibold))
                    Spacer()
                    if persist {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text("now").font(.caption2).foregroundStyle(.secondary)
                }
                Text(title.isEmpty ? "(empty title)" : title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(2)
                Text(message.isEmpty ? "(empty body)" : message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
        }
        .padding(12)
        .frame(width: 360, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 16, x: 0, y: 6)
        // macOS draws the close button as a small disc straddling the top-left corner,
        // shown only while the pointer is over the banner.
        .overlay(alignment: .topLeading) {
            if hovering {
                CloseButton(action: onDismiss)
                    .offset(x: -NotificationBannerView.closeOverhang,
                            y: -NotificationBannerView.closeOverhang)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.12), value: hovering)
        // Room for the overhanging close button, so the panel does not clip it.
        .padding([.top, .leading], NotificationBannerView.closeOverhang)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }

    static let closeOverhang: CGFloat = 7
}

private struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 18, height: 18)
                .background(.regularMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.12), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(.plain)
        .help("Close")
    }
}
