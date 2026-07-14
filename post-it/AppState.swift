import AppKit
import Combine

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    let recents = RecentCapturesStore()
    let panels = FloatingPanelManager()
    private let overlay = SelectionOverlayController()

    @Published var autoSaveEnabled = UserDefaults.standard.bool(forKey: "autoSaveEnabled") {
        didSet { UserDefaults.standard.set(autoSaveEnabled, forKey: "autoSaveEnabled") }
    }

    func captureAndFloat() {
        overlay.begin { [weak self] selection in
            guard let self, let selection else { return }
            let cocoaRect = CoordinateConversion.rounded(selection)
            let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
            let cgRect = CoordinateConversion.cgRect(
                fromCocoa: cocoaRect,
                primaryScreenHeight: primaryHeight
            )
            // 오버레이가 화면에서 완전히 사라진 뒤 캡처되도록 잠깐 기다린다
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                DispatchQueue.global(qos: .userInitiated).async {
                    let url = CaptureService.capture(cgRect: cgRect)
                    DispatchQueue.main.async {
                        guard let url else { return }
                        // 자동 저장이 켜져 있으면 즉시 데스크탑에 저장하고
                        // 이후 참조(최근 목록·플로팅)는 저장본을 가리킨다
                        let finalURL = self.autoSaveEnabled
                            ? (CaptureService.saveToDesktop(url) ?? url)
                            : url
                        self.recents.add(finalURL)
                        self.panels.show(imageURL: finalURL, at: cocoaRect)
                    }
                }
            }
        }
    }

    func refloat(_ url: URL) {
        panels.show(imageURL: url, at: nil)
    }
}
