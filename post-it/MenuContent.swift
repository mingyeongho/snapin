import ServiceManagement
import SwiftUI

struct MenuContent: View {
    @ObservedObject var recents: RecentCapturesStore
    @ObservedObject var appState: AppState
    let onCapture: () -> Void
    let onRefloat: (URL) -> Void
    let onCloseAll: () -> Void

    var body: some View {
        Button("영역 캡처", systemImage: "camera.viewfinder", action: onCapture)
            .keyboardShortcut("4", modifiers: [.command, .shift])
        if !recents.captures.isEmpty {
            Menu("최근 캡처", systemImage: "clock.arrow.circlepath") {
                ForEach(recents.captures, id: \.self) { url in
                    Button {
                        onRefloat(url)
                    } label: {
                        if let thumb = Self.thumbnail(for: url) {
                            Image(nsImage: thumb)
                        }
                        Text(url.deletingPathExtension().lastPathComponent)
                    }
                }
            }
        }
        Button("모든 플로팅 닫기", systemImage: "rectangle.stack.badge.minus", action: onCloseAll)
        Divider()
        Toggle(isOn: $appState.autoSaveEnabled) {
            Label("자동 저장", systemImage: "square.and.arrow.down")
        }
        LaunchAtLoginToggle()
        Divider()
        Button("종료", systemImage: "power") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    /// 메뉴 항목용 소형 썸네일 (높이 24pt, 비율 유지)
    static func thumbnail(for url: URL) -> NSImage? {
        guard let image = NSImage(contentsOf: url) else { return nil }
        let height: CGFloat = 24
        let width = max(1, height * image.size.width / max(image.size.height, 1))
        let thumb = NSImage(size: NSSize(width: width, height: height))
        thumb.lockFocus()
        image.draw(
            in: NSRect(x: 0, y: 0, width: width, height: height),
            from: .zero,
            operation: .sourceOver,
            fraction: 1
        )
        thumb.unlockFocus()
        return thumb
    }
}

struct LaunchAtLoginToggle: View {
    @State private var enabled = SMAppService.mainApp.status == .enabled

    var body: some View {
        Toggle(isOn: Binding(
            get: { enabled },
            set: { newValue in
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                    enabled = newValue
                } catch {
                    NSLog("로그인 항목 변경 실패: \(error)")
                    enabled = SMAppService.mainApp.status == .enabled
                }
            }
        )) {
            Label("로그인 시 자동 실행", systemImage: "person.badge.key")
        }
    }
}
