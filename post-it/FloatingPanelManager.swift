import AppKit
import SwiftUI

/// 클릭하면 키 입력을 받아 ⌘C(이미지 복사)를 처리하는 플로팅 패널.
private final class FloatingPanel: NSPanel {
    var onCopy: (() -> Void)?

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        // 비활성 앱에는 키 이벤트가 전달되지 않으므로,
        // 패널을 클릭하는 순간 앱을 활성화해 ⌘C를 받을 수 있게 한다
        if event.type == .leftMouseDown {
            NSApp.activate(ignoringOtherApps: true)
            makeKey()
        }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers?.lowercased() == "c" {
            NSLog("플로팅 이미지 클립보드 복사 실행")
            onCopy?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class FloatingPanelManager {
    private var panels: [NSPanel] = []
    private var cascadeIndex = 0

    /// selection이 있으면 캡처한 바로 그 위치·크기로 띄우고, 없으면 화면 중앙 계단식.
    func show(imageURL: URL, at selection: NSRect? = nil) {
        guard let image = NSImage(contentsOf: imageURL) else { return }

        let panel = FloatingPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.onCopy = { [weak panel] in
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            if let data = try? Data(contentsOf: imageURL) {
                pasteboard.setData(data, forType: .png)
            } else {
                pasteboard.writeObjects([image])
            }
            // 복사됐다는 짧은 깜빡임 피드백
            guard let panel else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.08
                panel.animator().alphaValue = 0.5
            }, completionHandler: {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.15
                    panel.animator().alphaValue = 1
                }
            })
        }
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
