import AppKit
import SwiftUI

@MainActor
final class FloatingPanelManager {
    private var panels: [NSPanel] = []
    private var cascadeIndex = 0

    /// selection이 있으면 캡처한 바로 그 위치·크기로 띄우고, 없으면 화면 중앙 계단식.
    func show(imageURL: URL, at selection: NSRect? = nil) {
        guard let image = NSImage(contentsOf: imageURL) else { return }

        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false

        if let selection {
            // 캡처한 위치·크기 그대로
            panel.setContentSize(selection.size)
            panel.contentAspectRatio = image.size
            panel.setFrameOrigin(selection.origin)
        } else {
            let size = initialSize(for: image)
            panel.setContentSize(size)
            panel.contentAspectRatio = image.size
            position(panel)
        }
        let minWidth = min(120, panel.frame.width)
        panel.minSize = NSSize(
            width: minWidth,
            height: minWidth * image.size.height / max(image.size.width, 1)
        )

        panel.contentView = NSHostingView(
            rootView: FloatingImageView(image: image) { [weak panel] in
                panel?.close()
            }
        )

        panel.orderFrontRegardless()
        panels.append(panel)

        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: panel,
            queue: .main
        ) { [weak self] note in
            guard let closing = note.object as? NSPanel else { return }
            Task { @MainActor in
                self?.panels.removeAll { $0 === closing }
            }
        }
    }

    func closeAll() {
        let open = panels
        panels.removeAll()
        open.forEach { $0.close() }
    }

    private func initialSize(for image: NSImage) -> NSSize {
        guard let screen = NSScreen.main else { return image.size }
        let maxW = screen.visibleFrame.width * 0.4
        let maxH = screen.visibleFrame.height * 0.4
        let scale = min(1, maxW / max(image.size.width, 1), maxH / max(image.size.height, 1))
        return NSSize(width: image.size.width * scale, height: image.size.height * scale)
    }

    private func position(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let vf = screen.visibleFrame
        let offset = CGFloat(cascadeIndex % 8) * 28
        cascadeIndex += 1
        panel.setFrameOrigin(NSPoint(
            x: vf.midX - panel.frame.width / 2 + offset,
            y: vf.midY - panel.frame.height / 2 - offset
        ))
    }
}
