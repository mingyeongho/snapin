import Combine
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
