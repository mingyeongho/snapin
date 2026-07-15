import AppKit
import Carbon.HIToolbox
import SwiftUI
import UniformTypeIdentifiers

/// 한글 등 다른 입력 소스에서도 동작하도록 문자 대신 물리 키 코드로 단축키를 판별한다.
/// (한글 모드에서는 charactersIgnoringModifiers가 "c"가 아니라 "ㅊ"으로 들어온다)
private func isCommand(_ event: NSEvent, keyCode: Int) -> Bool {
    event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
        && event.keyCode == UInt16(keyCode)
}

private func isCommandC(_ event: NSEvent) -> Bool { isCommand(event, keyCode: kVK_ANSI_C) }
private func isCommandS(_ event: NSEvent) -> Bool { isCommand(event, keyCode: kVK_ANSI_S) }

/// 클릭하면 키 입력을 받아 ⌘C(이미지 복사)를 처리하는 플로팅 패널.
private final class FloatingPanel: NSPanel {
    var onCopy: (() -> Void)?
    var onPreview: (() -> Void)?
    var onSave: (() -> Void)?
    var onFocusChange: ((Bool) -> Void)?

    override func becomeKey() {
        super.becomeKey()
        onFocusChange?(true)
    }

    override func resignKey() {
        super.resignKey()
        onFocusChange?(false)
    }

    override var canBecomeKey: Bool { true }


    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown {
            NSApp.activate(ignoringOtherApps: true)
            makeKey()
        }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if isCommandC(event) {
            onCopy?()
            return true
        }
        if isCommandS(event) {
            onSave?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if isCommandC(event) {
            onCopy?()
            return
        }
        if isCommandS(event) {
            onSave?()
            return
        }
        if event.keyCode == UInt16(kVK_Space),
           event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty {
            onPreview?()
            return
        }
        super.keyDown(with: event)
    }
}

@MainActor
final class FloatingPanelManager {
    private var panels: [NSPanel] = []
    /// 캡처 패널별로 열려 있는 메모 탭
    private var memoPanels: [ObjectIdentifier: NSPanel] = [:]
    private var cascadeIndex = 0
    private var keyMonitor: Any?

    init() {
        // responder 체인을 타지 않고 앱에 들어온 ⌘C를 직접 감지한다
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let panel = NSApp.keyWindow as? FloatingPanel else { return event }
            // 메모 입력 중에는 단축키를 가로채지 않는다 (⌘C = 텍스트 복사).
            // 단 ⌘S는 예외: 입력 중에도 저장(메모 패널이면 Obsidian 내보내기)을 실행한다
            if panel.firstResponder is NSTextView {
                if isCommandS(event) {
                    panel.onSave?()
                    return nil
                }
                return event
            }
            if isCommandC(event) {
                DebugLog.write("⌘C 감지 → 복사 실행")
                panel.onCopy?()
                return nil
            }
            if isCommandS(event) {
                DebugLog.write("⌘S 감지 → 저장 실행")
                panel.onSave?()
                return nil
            }
            return event
        }
    }

    /// selection이 있으면 캡처한 바로 그 위치·크기로 띄우고, 없으면 화면 중앙 계단식.
    func show(imageURL: URL, at selection: NSRect? = nil) {
        guard let image = NSImage(contentsOf: imageURL) else { return }

        // nonactivatingPanel을 빼서 클릭 시 OS가 앱을 활성화하게 한다
        // (macOS 14+ 협조적 활성화에서 코드 호출은 거부될 수 있음)
        let panel = FloatingPanel(
            contentRect: .zero,
            styleMask: [.borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.onCopy = { [weak panel] in
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            // NSImage 객체로 쓰면 TIFF/PNG 등 여러 형식이 함께 제공되어
            // 어떤 앱에든 붙여넣을 수 있다
            let success = pasteboard.writeObjects([image])
            DebugLog.write("클립보드 복사 실행: 성공=\(success)")
            if let panel { Self.blink(panel) }
        }
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // 배경 드래그를 켜면 메모 입력칸 클릭이 창 이동으로 흡수되므로,
        // 창 이동은 이미지의 WindowDragGesture로만 처리한다
        panel.isMovableByWindowBackground = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        // 그림자는 뷰(SwiftUI)에서 투명 여백에 직접 그린다
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false

        // 드롭 섀도 공간: 창은 이미지보다 margin만큼 크고, 이미지는 캡처 위치에 정확히 놓인다
        let margin = FloatingImageView.shadowMargin
        if let selection {
            panel.setContentSize(NSSize(
                width: selection.width + margin * 2,
                height: selection.height + margin * 2
            ))
            panel.contentAspectRatio = NSSize(
                width: selection.width + margin * 2,
                height: selection.height + margin * 2
            )
            panel.setFrameOrigin(NSPoint(
                x: selection.origin.x - margin,
                y: selection.origin.y - margin
            ))
        } else {
            let size = initialSize(for: image)
            panel.setContentSize(NSSize(
                width: size.width + margin * 2,
                height: size.height + margin * 2
            ))
            panel.contentAspectRatio = NSSize(
                width: size.width + margin * 2,
                height: size.height + margin * 2
            )
            position(panel)
        }
        let minWidth = min(120, panel.frame.width - margin * 2)
        panel.minSize = NSSize(
            width: minWidth + margin * 2,
            height: minWidth * image.size.height / max(image.size.width, 1) + margin * 2
        )

        // 메모 제목 기본값은 저장될 파일명 (확장자 제외)
        let memoState = CaptureMemoState(
            title: imageURL.deletingPathExtension().lastPathComponent
        )

        panel.onPreview = {
            Self.openInPreviewApp(imageURL)
        }
        panel.onSave = { [weak panel] in
            Self.saveWithDialog(imageURL: imageURL, suggestedTitle: memoState.title, panel: panel)
        }

        let focusState = FloatingFocusState()
        panel.onFocusChange = { focusState.isFocused = $0 }

        panel.contentView = NSHostingView(
            rootView: FloatingImageView(
                image: image,
                focusState: focusState,
                memoState: memoState,
                onClose: { [weak panel] in panel?.close() },
                onCopy: { [weak panel] in panel?.onCopy?() },
                onSave: { [weak panel] in (panel as? FloatingPanel)?.onSave?() },
                onPreview: { [weak panel] in (panel as? FloatingPanel)?.onPreview?() },
                onObsidianSave: { [weak panel] in
                    if ObsidianExporter.export(imageURL: imageURL, memo: memoState),
                       let panel {
                        Self.blink(panel)
                    }
                },
                onPinChange: { [weak panel] pinned in
                    // 고정 ON: 모든 데스크톱(스페이스)에 따라다님
                    // 고정 OFF: 항상 위 유지하되 현재 데스크톱에만 남음
                    panel?.collectionBehavior = pinned
                        ? [.canJoinAllSpaces, .fullScreenAuxiliary]
                        : [.fullScreenAuxiliary]
                },
                onMemoToggle: { [weak self, weak panel] in
                    guard let self, let panel = panel as? FloatingPanel else { return }
                    self.toggleMemoPanel(for: panel, imageURL: imageURL, memoState: memoState)
                }
            )
        )

        panel.orderFrontRegardless()
        // NSHostingView가 창 속성을 되돌릴 수 있으므로 표시 후 시스템 그림자를 재차 차단
        panel.hasShadow = false
        panel.invalidateShadow()
        // 새 플로팅은 즉시 포커스: 캡처 직후 ⌘C/⌘S/Space가 바로 동작한다
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKey()
        panels.append(panel)

        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: panel,
            queue: .main
        ) { [weak self] note in
            guard let closing = note.object as? NSPanel else { return }
            Task { @MainActor in
                guard let self else { return }
                self.panels.removeAll { $0 === closing }
                // 캡처가 닫히면 딸린 메모 탭도 함께 닫는다
                if let memoPanel = self.memoPanels.removeValue(forKey: ObjectIdentifier(closing)) {
                    memoPanel.close()
                }
            }
        }
    }

    func closeAll() {
        let open = panels
        panels.removeAll()
        open.forEach { $0.close() }
    }

    /// 캡처 옆에 400x400 메모 탭을 열거나 닫는다.
    private func toggleMemoPanel(
        for capturePanel: FloatingPanel,
        imageURL: URL,
        memoState: CaptureMemoState
    ) {
        let key = ObjectIdentifier(capturePanel)
        if let existing = memoPanels.removeValue(forKey: key) {
            existing.close()
            memoState.isMemoOpen = false
            return
        }

        let memoPanel = FloatingPanel(
            contentRect: .zero,
            styleMask: [.borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        memoPanel.level = .floating
        memoPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        memoPanel.backgroundColor = .clear
        memoPanel.isOpaque = false
        memoPanel.isReleasedWhenClosed = false
        memoPanel.hidesOnDeactivate = false
        memoPanel.setContentSize(NSSize(width: 400, height: 400))
        // 메모 패널에서 ⌘S = Obsidian으로 내보내기 (입력 중에도 동작)
        memoPanel.onSave = { [weak memoPanel] in
            if ObsidianExporter.export(imageURL: imageURL, memo: memoState),
               let memoPanel {
                Self.blink(memoPanel)
            }
        }
        memoPanel.contentView = NSHostingView(
            rootView: MemoPanelView(state: memoState) { [weak self, weak capturePanel] in
                guard let self, let capturePanel else { return }
                self.toggleMemoPanel(for: capturePanel, imageURL: imageURL, memoState: memoState)
            }
        )

        // 캡처 이미지 오른쪽에 상단 정렬로 배치, 화면을 벗어나면 왼쪽에
        let margin = FloatingImageView.shadowMargin
        let captureFrame = capturePanel.frame
        var origin = NSPoint(
            x: captureFrame.maxX - margin + 8,
            y: captureFrame.maxY - margin - 400
        )
        if let screen = capturePanel.screen ?? NSScreen.main {
            if origin.x + 400 > screen.visibleFrame.maxX {
                origin.x = captureFrame.minX + margin - 8 - 400
            }
            origin.y = max(screen.visibleFrame.minY, origin.y)
        }
        memoPanel.setFrameOrigin(origin)

        memoPanel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        memoPanel.makeKey()
        memoPanels[key] = memoPanel
        memoState.isMemoOpen = true
    }

    /// 캡처 파일을 미리보기(Preview) 앱으로 연다.
    private static func openInPreviewApp(_ url: URL) {
        if let previewApp = NSWorkspace.shared
            .urlForApplication(withBundleIdentifier: "com.apple.Preview") {
            NSWorkspace.shared.open(
                [url],
                withApplicationAt: previewApp,
                configuration: NSWorkspace.OpenConfiguration()
            )
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    /// 파일명과 저장 위치를 고를 수 있는 표준 저장 대화상자를 띄운다.
    /// 기본 파일명은 메모 탭의 제목을 따른다.
    private static func saveWithDialog(imageURL: URL, suggestedTitle: String, panel: NSPanel?) {
        let savePanel = NSSavePanel()
        let title = suggestedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        savePanel.nameFieldStringValue = title.isEmpty
            ? imageURL.lastPathComponent
            : (title.hasSuffix(".png") ? title : title + ".png")
        savePanel.allowedContentTypes = [.png]
        savePanel.directoryURL = FileManager.default
            .urls(for: .desktopDirectory, in: .userDomainMask).first
        savePanel.canCreateDirectories = true

        NSApp.activate(ignoringOtherApps: true)
        guard savePanel.runModal() == .OK, let dest = savePanel.url else { return }
        do {
            let data = try Data(contentsOf: imageURL)
            try data.write(to: dest)
            if let panel { blink(panel) }
        } catch {
            DebugLog.write("저장 실패: \(error)")
        }
    }

    /// 동작이 실행됐다는 짧은 깜빡임 피드백
    private static func blink(_ panel: NSPanel) {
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
