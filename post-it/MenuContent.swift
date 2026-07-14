import ServiceManagement
import SwiftUI

struct MenuContent: View {
    @ObservedObject var recents: RecentCapturesStore
    @ObservedObject var appState: AppState
    let onCapture: () -> Void
    let onRefloat: (URL) -> Void
    let onCloseAll: () -> Void

    var body: some View {
        Button("영역 캡처 (⇧⌘4)", action: onCapture)
        if !recents.captures.isEmpty {
            Menu("최근 캡처") {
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
        Button("모든 플로팅 닫기", action: onCloseAll)
        Divider()
        Toggle("자동 저장", isOn: $appState.autoSaveEnabled)
        LaunchAtLoginToggle()
        Divider()
        Button("종료") { NSApp.terminate(nil) }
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
        Toggle("로그인 시 자동 실행", isOn: Binding(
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
        ))
    }
}
