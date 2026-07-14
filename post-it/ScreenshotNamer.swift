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
