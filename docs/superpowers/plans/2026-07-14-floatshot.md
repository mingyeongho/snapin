# FloatShot Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ⇧⌘4로 영역 캡처하면 이미지가 플로팅 윈도우로 떠 있고 `~/Desktop`에 PNG로 자동 저장되는 macOS 메뉴바 앱.

**Architecture:** Swift Package(executable) → 빌드 스크립트로 `.app` 번들 생성. SwiftUI `MenuBarExtra`가 메뉴바 UI, Carbon `RegisterEventHotKey`가 전역 단축키, `/usr/sbin/screencapture -i` 서브프로세스가 네이티브 영역 선택 캡처, AppKit `NSPanel`이 플로팅 윈도우 담당.

**Tech Stack:** Swift 6 툴체인(언어 모드 v5), SwiftUI, AppKit, Carbon(HotKey), ServiceManagement(SMAppService), swift-testing.

## Global Constraints

- macOS 14+ 타깃 (`platforms: [.macOS(.v14)]`)
- swift-tools-version 6.0, 타깃별 `.swiftLanguageMode(.v5)` (strict concurrency 회피)
- 외부 패키지 의존성 없음
- 번들 ID: `com.mingyeongho.FloatShot`
- 저장 파일명: `스크린샷 yyyy-MM-dd a h.mm.ss.png` (ko_KR, 예: `스크린샷 2026-07-14 오후 3.24.15.png`)
- 최근 캡처 최대 10개
- 커밋 메시지는 한국어 Conventional Commits (commit-convention 스킬)

## File Structure

```
FloatShot/
├── Package.swift
├── scripts/build-app.sh            # .app 번들 생성 + ad-hoc 서명
├── Sources/FloatShot/
│   ├── FloatShotApp.swift          # @main, MenuBarExtra, AppDelegate
│   ├── AppState.swift              # 캡처→저장→플로팅 흐름 조립 (MainActor 싱글턴)
│   ├── HotKeyManager.swift         # Carbon ⇧⌘4 전역 등록
│   ├── CaptureService.swift        # screencapture -i 실행
│   ├── ScreenshotNamer.swift       # 파일명 생성 (순수 로직)
│   ├── RecentCapturesStore.swift   # 최근 캡처 목록 (순수 로직)
│   ├── FloatingPanelManager.swift  # NSPanel 생성/관리
│   ├── FloatingImageView.swift     # 패널 내부 SwiftUI 뷰
│   └── MenuContent.swift           # 메뉴바 메뉴 + 로그인 자동 실행 토글
└── Tests/FloatShotTests/
    ├── ScreenshotNamerTests.swift
    └── RecentCapturesStoreTests.swift
```

---

### Task 1: 패키지 스캐폴드 + 메뉴바 앱 뼈대 + 빌드 스크립트

**Files:**
- Create: `Package.swift`, `Sources/FloatShot/FloatShotApp.swift`, `scripts/build-app.sh`, `.gitignore`

**Interfaces:**
- Produces: 빌드 가능한 실행 파일. `AppDelegate.applicationDidFinishLaunching`이 이후 태스크의 배선 지점.

- [ ] **Step 1: Package.swift 작성**

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FloatShot",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "FloatShot",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "FloatShotTests",
            dependencies: ["FloatShot"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
```

- [ ] **Step 2: `.gitignore` 작성**

```
.build/
build/
.DS_Store
```

- [ ] **Step 3: 최소 앱 작성** — `Sources/FloatShot/FloatShotApp.swift`

```swift
import SwiftUI

@main
struct FloatShotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("FloatShot", systemImage: "camera.viewfinder") {
            Button("종료") { NSApp.terminate(nil) }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
```

빈 테스트 파일도 생성: `Tests/FloatShotTests/ScreenshotNamerTests.swift`

```swift
import Testing
@testable import FloatShot
```

- [ ] **Step 4: 빌드 스크립트 작성** — `scripts/build-app.sh`

```bash
#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
APP=build/FloatShot.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/FloatShot "$APP/Contents/MacOS/FloatShot"
cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>FloatShot</string>
    <key>CFBundleIdentifier</key><string>com.mingyeongho.FloatShot</string>
    <key>CFBundleName</key><string>FloatShot</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF
codesign --force -s - "$APP"
echo "Built: $APP"
```

`chmod +x scripts/build-app.sh`

- [ ] **Step 5: 빌드 확인**

Run: `swift build && ./scripts/build-app.sh`
Expected: `Built: build/FloatShot.app` 출력, 에러 없음.

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "기능: 메뉴바 앱 뼈대와 .app 번들 빌드 스크립트 추가"
```

---

### Task 2: ScreenshotNamer (TDD)

**Files:**
- Create: `Sources/FloatShot/ScreenshotNamer.swift`
- Test: `Tests/FloatShotTests/ScreenshotNamerTests.swift`

**Interfaces:**
- Produces: `ScreenshotNamer.filename(for: Date, locale: Locale) -> String`, `ScreenshotNamer.nextURL(in: URL, date: Date) -> URL` — Task 4의 `CaptureService`가 사용.

- [ ] **Step 1: 실패하는 테스트 작성** — `Tests/FloatShotTests/ScreenshotNamerTests.swift` 전체 교체

```swift
import Foundation
import Testing
@testable import FloatShot

@Suite struct ScreenshotNamerTests {
    private func makeDate(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone.current
        return cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))!
    }

    @Test func 오후_시각_파일명() {
        let date = makeDate(2026, 7, 14, 15, 24, 15)
        #expect(ScreenshotNamer.filename(for: date) == "스크린샷 2026-07-14 오후 3.24.15.png")
    }

    @Test func 오전_한자리_시각_파일명() {
        let date = makeDate(2026, 1, 2, 9, 5, 7)
        #expect(ScreenshotNamer.filename(for: date) == "스크린샷 2026-01-02 오전 9.05.07.png")
    }

    @Test func nextURL은_디렉토리에_파일명을_붙인다() {
        let dir = URL(fileURLWithPath: "/Users/test/Desktop")
        let date = makeDate(2026, 7, 14, 15, 24, 15)
        let url = ScreenshotNamer.nextURL(in: dir, date: date)
        #expect(url.path == "/Users/test/Desktop/스크린샷 2026-07-14 오후 3.24.15.png")
    }
}
```

- [ ] **Step 2: 실패 확인**

Run: `swift test`
Expected: FAIL — `cannot find 'ScreenshotNamer'`

- [ ] **Step 3: 구현** — `Sources/FloatShot/ScreenshotNamer.swift`

```swift
import Foundation

enum ScreenshotNamer {
    static func filename(for date: Date, locale: Locale = Locale(identifier: "ko_KR")) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "yyyy-MM-dd a h.mm.ss"
        return "스크린샷 \(formatter.string(from: date)).png"
    }

    static func nextURL(in directory: URL, date: Date = Date()) -> URL {
        directory.appendingPathComponent(filename(for: date))
    }
}
```

- [ ] **Step 4: 통과 확인**

Run: `swift test`
Expected: 3 tests PASS

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "기능: macOS 형식 스크린샷 파일명 생성기 추가"
```

---

### Task 3: RecentCapturesStore (TDD)

**Files:**
- Create: `Sources/FloatShot/RecentCapturesStore.swift`
- Test: `Tests/FloatShotTests/RecentCapturesStoreTests.swift`

**Interfaces:**
- Produces: `RecentCapturesStore` (ObservableObject) — `captures: [URL]`, `add(_ url: URL)`, `prune()`. Task 4의 `AppState`, Task 6의 `MenuContent`가 사용.

- [ ] **Step 1: 실패하는 테스트 작성** — `Tests/FloatShotTests/RecentCapturesStoreTests.swift`

```swift
import Foundation
import Testing
@testable import FloatShot

@Suite struct RecentCapturesStoreTests {
    private func url(_ name: String) -> URL { URL(fileURLWithPath: "/tmp/\(name).png") }

    @Test func 최신_항목이_앞에_온다() {
        let store = RecentCapturesStore(fileExists: { _ in true })
        store.add(url("a"))
        store.add(url("b"))
        #expect(store.captures == [url("b"), url("a")])
    }

    @Test func 중복_추가시_맨앞으로_이동한다() {
        let store = RecentCapturesStore(fileExists: { _ in true })
        store.add(url("a"))
        store.add(url("b"))
        store.add(url("a"))
        #expect(store.captures == [url("a"), url("b")])
    }

    @Test func 최대_개수를_넘으면_오래된_것부터_제거된다() {
        let store = RecentCapturesStore(maxCount: 3, fileExists: { _ in true })
        for i in 1...5 { store.add(url("\(i)")) }
        #expect(store.captures == [url("5"), url("4"), url("3")])
    }

    @Test func prune은_없는_파일을_제거한다() {
        let store = RecentCapturesStore(fileExists: { $0.lastPathComponent != "gone.png" })
        store.add(url("keep"))
        store.add(url("gone"))
        store.prune()
        #expect(store.captures == [url("keep")])
    }
}
```

- [ ] **Step 2: 실패 확인**

Run: `swift test`
Expected: FAIL — `cannot find 'RecentCapturesStore'`

- [ ] **Step 3: 구현** — `Sources/FloatShot/RecentCapturesStore.swift`

```swift
import Foundation

final class RecentCapturesStore: ObservableObject {
    @Published private(set) var captures: [URL] = []

    private let maxCount: Int
    private let fileExists: (URL) -> Bool

    init(
        maxCount: Int = 10,
        fileExists: @escaping (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) {
        self.maxCount = maxCount
        self.fileExists = fileExists
    }

    func add(_ url: URL) {
        captures.removeAll { $0 == url }
        captures.insert(url, at: 0)
        if captures.count > maxCount {
            captures.removeLast(captures.count - maxCount)
        }
    }

    func prune() {
        captures.removeAll { !fileExists($0) }
    }
}
```

- [ ] **Step 4: 통과 확인**

Run: `swift test`
Expected: 7 tests PASS (Task 2의 3개 포함)

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "기능: 최근 캡처 목록 저장소 추가"
```

---

### Task 4: CaptureService + HotKeyManager + AppState 배선

**Files:**
- Create: `Sources/FloatShot/CaptureService.swift`, `Sources/FloatShot/HotKeyManager.swift`, `Sources/FloatShot/AppState.swift`
- Modify: `Sources/FloatShot/FloatShotApp.swift`

**Interfaces:**
- Consumes: `ScreenshotNamer.nextURL(in:date:)`, `RecentCapturesStore`
- Produces: `AppState.shared` (`recents`, `panels`는 Task 5에서 추가, `captureAndFloat()`, `refloat(_:)`), `HotKeyManager` (`onHotKey: (() -> Void)?`, `register()`), `CaptureService.captureInteractive() -> URL?`
- 주의: 이 태스크 시점에는 `FloatingPanelManager`가 없으므로 `AppState`의 패널 관련 코드는 Task 5에서 추가한다. 여기서는 캡처 성공 시 `recents.add`와 `NSLog`까지만.

- [ ] **Step 1: CaptureService 작성** — `Sources/FloatShot/CaptureService.swift`

```swift
import Foundation

enum CaptureService {
    /// 네이티브 영역 선택 UI를 띄워 캡처한다. 블로킹 호출이므로 백그라운드 큐에서 부를 것.
    /// ESC로 취소하면 파일이 생성되지 않아 nil을 반환한다.
    static func captureInteractive() -> URL? {
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
        let url = ScreenshotNamer.nextURL(in: desktop)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", url.path]
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            NSLog("screencapture 실행 실패: \(error)")
            return nil
        }
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
```

- [ ] **Step 2: HotKeyManager 작성** — `Sources/FloatShot/HotKeyManager.swift`

```swift
import Carbon

final class HotKeyManager {
    var onHotKey: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    /// ⇧⌘4 전역 단축키 등록. 시스템 스크린샷 단축키가 켜져 있으면 시스템이 우선한다.
    func register() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }
                let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                manager.onHotKey?()
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )
        let hotKeyID = EventHotKeyID(signature: OSType(0x464C_5348), id: 1) // "FLSH"
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_4),
            UInt32(cmdKey | shiftKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status != noErr {
            NSLog("전역 단축키 등록 실패: \(status)")
        }
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let eventHandler { RemoveEventHandler(eventHandler) }
    }
}
```

- [ ] **Step 3: AppState 작성** — `Sources/FloatShot/AppState.swift`

```swift
import AppKit

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    let recents = RecentCapturesStore()

    func captureAndFloat() {
        DispatchQueue.global(qos: .userInitiated).async {
            let url = CaptureService.captureInteractive()
            DispatchQueue.main.async {
                guard let url else { return }
                self.recents.add(url)
                self.float(url)
            }
        }
    }

    func refloat(_ url: URL) {
        float(url)
    }

    private func float(_ url: URL) {
        // Task 5에서 FloatingPanelManager로 교체
        NSLog("캡처 저장됨: \(url.path)")
    }
}
```

- [ ] **Step 4: 앱에 배선** — `Sources/FloatShot/FloatShotApp.swift` 전체 교체

```swift
import SwiftUI

@main
struct FloatShotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("FloatShot", systemImage: "camera.viewfinder") {
            Button("영역 캡처 (⇧⌘4)") { AppState.shared.captureAndFloat() }
            Divider()
            Button("종료") { NSApp.terminate(nil) }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let hotKey = HotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        hotKey.onHotKey = { AppState.shared.captureAndFloat() }
        hotKey.register()
    }
}
```

- [ ] **Step 5: 빌드 + 수동 검증**

Run: `swift build && swift test && ./scripts/build-app.sh && open build/FloatShot.app`
Expected: 빌드/테스트 통과. 메뉴바의 "영역 캡처" 클릭 → 십자선 → 영역 선택 → `~/Desktop`에 `스크린샷 ....png` 생성. (⇧⌘4는 시스템 단축키 해제 전이면 시스템이 우선함 — 정상)

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "기능: 전역 단축키와 네이티브 영역 캡처 연결"
```

---

### Task 5: 플로팅 패널

**Files:**
- Create: `Sources/FloatShot/FloatingPanelManager.swift`, `Sources/FloatShot/FloatingImageView.swift`
- Modify: `Sources/FloatShot/AppState.swift`

**Interfaces:**
- Consumes: `AppState.float(_:)` 자리
- Produces: `FloatingPanelManager` — `show(imageURL: URL)`, `closeAll()`. Task 6의 메뉴가 `closeAll()` 사용.

- [ ] **Step 1: 패널 내부 뷰 작성** — `Sources/FloatShot/FloatingImageView.swift`

```swift
import SwiftUI

struct FloatingImageView: View {
    let image: NSImage
    let onClose: () -> Void

    @State private var hovering = false

    var body: some View {
        Image(nsImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(.white.opacity(0.25), lineWidth: 1)
            )
            .overlay(alignment: .topTrailing) {
                if hovering {
                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(.white, .black.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                    .padding(6)
                }
            }
            .onHover { hovering = $0 }
            .onTapGesture(count: 2, perform: onClose)
    }
}
```

- [ ] **Step 2: 패널 매니저 작성** — `Sources/FloatShot/FloatingPanelManager.swift`

```swift
import AppKit
import SwiftUI

@MainActor
final class FloatingPanelManager {
    private var panels: [NSPanel] = []
    private var cascadeIndex = 0

    func show(imageURL: URL) {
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

        let size = initialSize(for: image)
        panel.setContentSize(size)
        panel.contentAspectRatio = image.size
        let minWidth: CGFloat = 120
        panel.minSize = NSSize(
            width: minWidth,
            height: minWidth * image.size.height / max(image.size.width, 1)
        )

        panel.contentView = NSHostingView(
            rootView: FloatingImageView(image: image) { [weak panel] in
                panel?.close()
            }
        )

        position(panel)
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
```

- [ ] **Step 3: AppState에 연결** — `Sources/FloatShot/AppState.swift`에서

`let recents = RecentCapturesStore()` 아래에 추가:

```swift
    let panels = FloatingPanelManager()
```

`private func float(_ url: URL)` 본문을 교체:

```swift
    private func float(_ url: URL) {
        panels.show(imageURL: url)
    }
```

- [ ] **Step 4: 빌드 + 수동 검증**

Run: `swift build && ./scripts/build-app.sh && pkill -x FloatShot; open build/FloatShot.app`
Expected: 캡처하면 화면 중앙에 이미지가 플로팅. 드래그 이동, 모서리 리사이즈(비율 유지), 호버 시 ✕ 버튼, 더블클릭 닫기, 여러 장 동시 표시(계단식 배치), 다른 앱 클릭해도 항상 위에 유지.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "기능: 캡처 이미지 플로팅 패널 추가"
```

---

### Task 6: 메뉴 완성 (최근 캡처 · 모든 플로팅 닫기 · 로그인 자동 실행 · 온보딩)

**Files:**
- Create: `Sources/FloatShot/MenuContent.swift`
- Modify: `Sources/FloatShot/FloatShotApp.swift`

**Interfaces:**
- Consumes: `RecentCapturesStore.captures/prune()`, `AppState.shared.captureAndFloat()/refloat(_:)`, `FloatingPanelManager.closeAll()`

- [ ] **Step 1: MenuContent 작성** — `Sources/FloatShot/MenuContent.swift`

```swift
import ServiceManagement
import SwiftUI

struct MenuContent: View {
    @ObservedObject var recents: RecentCapturesStore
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
```

- [ ] **Step 2: 앱 본체 교체** — `Sources/FloatShot/FloatShotApp.swift` 전체 교체

```swift
import SwiftUI

@main
struct FloatShotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("FloatShot", systemImage: "camera.viewfinder") {
            MenuContent(
                recents: AppState.shared.recents,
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
        alert.messageText = "FloatShot 최초 설정"
        alert.informativeText = """
        ⇧⌘4를 FloatShot이 사용하려면 macOS 기본 단축키를 해제해야 합니다.

        시스템 설정 → 키보드 → 키보드 단축키… → 스크린샷에서
        "선택한 부분의 그림을 파일로 저장" (⇧⌘4)을 체크 해제하세요.

        첫 캡처 시 화면 기록 권한 요청이 뜨면 허용해 주세요.
        """
        alert.addButton(withTitle: "확인")
        alert.runModal()
    }
}
```

- [ ] **Step 3: 빌드 + 수동 검증**

Run: `swift build && swift test && ./scripts/build-app.sh && pkill -x FloatShot; open build/FloatShot.app`
Expected: 첫 실행 시 온보딩 알림 1회. 메뉴에 최근 캡처 목록(캡처 후), 클릭 시 재플로팅, 모든 플로팅 닫기 동작, 로그인 자동 실행 토글 유지(.app 번들 실행 시), 종료 동작.

- [ ] **Step 4: Commit**

```bash
git add -A && git commit -m "기능: 메뉴 완성 - 최근 캡처, 모든 플로팅 닫기, 로그인 자동 실행, 온보딩 안내"
```

---

## 수동 통합 검증 체크리스트 (전체 완료 후)

1. 시스템 설정 → 키보드 단축키 → 스크린샷에서 ⇧⌘4 해제
2. `open build/FloatShot.app` → 메뉴바 아이콘 확인
3. ⇧⌘4 → 십자선 → 영역 드래그 → 플로팅 + `~/Desktop`에 PNG 저장 확인
4. ESC로 캡처 취소 → 아무 일도 없음 (파일 미생성)
5. 연속 3회 캡처 → 3장 동시 플로팅(계단식), 각각 드래그/리사이즈/닫기
6. 스페이스 전환/전체화면 앱 위에서도 플로팅 유지 확인
