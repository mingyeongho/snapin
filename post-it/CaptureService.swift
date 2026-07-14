import CoreGraphics
import Foundation

enum CaptureService {
    /// 지정한 CG 전역 좌표 영역을 캡처해 임시 폴더에 PNG로 저장한다.
    /// 데스크탑 저장은 자동 저장 설정 또는 "저장" 메뉴로 별도 수행한다.
    /// 블로킹 호출이므로 백그라운드 큐에서 부를 것.
    static func capture(cgRect: CGRect) -> URL? {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("captures", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = ScreenshotNamer.nextURL(in: dir)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        let region = "-R\(Int(cgRect.origin.x)),\(Int(cgRect.origin.y)),\(Int(cgRect.width)),\(Int(cgRect.height))"
        process.arguments = [region, url.path]
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            DebugLog.write("screencapture 실행 실패: \(error)")
            return nil
        }
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// 캡처 파일을 원래 파일명 그대로 데스크탑에 저장한다.
    /// 이미 데스크탑에 있으면 그대로 그 경로를 돌려준다.
    @discardableResult
    static func saveToDesktop(_ url: URL) -> URL? {
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
        let dest = desktop.appendingPathComponent(url.lastPathComponent)
        guard url != dest else { return dest }
        if !FileManager.default.fileExists(atPath: dest.path) {
            do {
                try FileManager.default.copyItem(at: url, to: dest)
            } catch {
                DebugLog.write("데스크탑 저장 실패: \(error)")
                return nil
            }
        }
        return dest
    }
}
