import CoreGraphics
import Foundation

enum CaptureService {
    /// 지정한 CG 전역 좌표 영역을 캡처해 데스크탑에 PNG로 저장한다.
    /// 블로킹 호출이므로 백그라운드 큐에서 부를 것.
    static func capture(cgRect: CGRect) -> URL? {
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
        let url = ScreenshotNamer.nextURL(in: desktop)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        let region = "-R\(Int(cgRect.origin.x)),\(Int(cgRect.origin.y)),\(Int(cgRect.width)),\(Int(cgRect.height))"
        process.arguments = [region, url.path]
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
