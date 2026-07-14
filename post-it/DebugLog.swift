import Foundation

/// 유니파이드 로그 대신 파일로 남기는 간단한 디버그 로그.
/// tail -f /tmp/post-it-debug.log 로 확인한다.
enum DebugLog {
    private static let url = URL(fileURLWithPath: "/tmp/post-it-debug.log")

    static func write(_ message: String) {
        let line = "\(Date()) \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url)
        }
    }
}
