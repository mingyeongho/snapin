import AppKit

/// 모든 화면 위에 어두운 오버레이를 깔고 드래그로 영역을 선택받는다.
/// 선택 좌표를 앱이 직접 알기 때문에 캡처·플로팅 위치를 오차 없이 맞출 수 있다.
@MainActor
final class SelectionOverlayController {
    private var windows: [OverlayWindow] = []
    private var keyMonitor: Any?
    private var completion: ((NSRect?) -> Void)?

    /// 선택이 끝나면 Cocoa 전역 좌표의 영역을, ESC나 클릭 취소면 nil을 돌려준다.
    func begin(completion: @escaping (NSRect?) -> Void) {
        guard windows.isEmpty else { return }
        self.completion = completion

        NSApp.activate(ignoringOtherApps: true)
        for screen in NSScreen.screens {
            let window = OverlayWindow(screen: screen)
            window.selectionView.onFinish = { [weak self] localRect in
                if let localRect {
                    self?.finish(NSRect(
                        x: screen.frame.origin.x + localRect.origin.x,
                        y: screen.frame.origin.y + localRect.origin.y,
                        width: localRect.width,
                        height: localRect.height
                    ))
                } else {
                    self?.finish(nil)
                }
            }
            window.orderFrontRegardless()
            window.makeKey()
            windows.append(window)
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                self?.finish(nil)
                return nil
            }
            return event
        }
    }

    private func finish(_ rect: NSRect?) {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        NSApp.deactivate()
        let callback = completion
        completion = nil
        callback?(rect)
    }
}

private final class OverlayWindow: NSWindow {
    let selectionView: SelectionView

    init(screen: NSScreen) {
        selectionView = SelectionView(frame: NSRect(origin: .zero, size: screen.frame.size))
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        level = .screenSaver
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        contentView = selectionView
    }

    override var canBecomeKey: Bool { true }
}

private final class SelectionView: NSView {
    /// 뷰 좌표계의 선택 영역. 드래그 없이 끝났으면 nil(취소).
    var onFinish: ((NSRect?) -> Void)?

    private var startPoint: NSPoint?
    private var currentPoint: NSPoint?

    private var selectionRect: NSRect? {
        guard let a = startPoint, let b = currentPoint else { return nil }
        return NSRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(a.x - b.x),
            height: abs(a.y - b.y)
        )
    }

    /// 키 상태가 아닌 오버레이(다른 모니터)에서도 첫 클릭이
    /// 포커스 이동으로 소비되지 않고 바로 드래그 시작으로 인식되게 한다.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.25).setFill()
        bounds.fill()
        if let rect = selectionRect {
            rect.fill(using: .clear)
            NSColor.white.withAlphaComponent(0.9).setStroke()
            let path = NSBezierPath(rect: rect.insetBy(dx: -0.5, dy: -0.5))
            path.lineWidth = 1
            path.stroke()
        }
    }

    override func mouseDown(with event: NSEvent) {
        startPoint = convert(event.locationInWindow, from: nil)
        currentPoint = startPoint
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        currentPoint = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        currentPoint = convert(event.locationInWindow, from: nil)
        let rect = selectionRect
        startPoint = nil
        currentPoint = nil
        if let rect, rect.width >= 4, rect.height >= 4 {
            onFinish?(rect)
        } else {
            onFinish?(nil)
        }
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }
}
