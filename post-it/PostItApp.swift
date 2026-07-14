import SwiftUI

@main
struct PostItApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Post-it", systemImage: "camera.viewfinder") {
            MenuContent(
                recents: AppState.shared.recents,
                appState: AppState.shared,
                onCapture: { AppState.shared.captureAndFloat() },
                onRefloat: { AppState.shared.refloat($0) },
                onCloseAll: { AppState.shared.panels.closeAll() }
            )
            .onAppear { AppState.shared.recents.prune() }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let hotKey = HotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 중복 실행 방지: 이미 다른 인스턴스가 떠 있으면 종료
        // (단축키·패널이 인스턴스별로 분산되는 문제 예방)
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        if NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).count > 1 {
            NSApp.terminate(nil)
            return
        }

        NSApp.setActivationPolicy(.accessory)
        hotKey.onHotKey = { AppState.shared.captureAndFloat() }
        hotKey.register()
        showOnboardingIfNeeded()
    }

    private func showOnboardingIfNeeded() {
        let key = "didShowOnboarding"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Post-it 최초 설정"
        alert.informativeText = """
        ⇧⌘4를 Post-it이 사용하려면 macOS 기본 단축키를 해제해야 합니다.

        시스템 설정 → 키보드 → 키보드 단축키… → 스크린샷에서
        "선택한 부분의 그림을 파일로 저장" (⇧⌘4)을 체크 해제하세요.

        첫 캡처 시 화면 기록 권한 요청이 뜨면 허용해 주세요.
        """
        alert.addButton(withTitle: "확인")
        alert.runModal()
    }
}
