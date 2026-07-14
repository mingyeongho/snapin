import AppKit
import Foundation

/// 캡처 이미지와 메모(제목·태그·마크다운)를 Obsidian 볼트로 내보낸다.
@MainActor
enum ObsidianExporter {
    struct Vault {
        let name: String
        let path: String
        let ts: Double
        let isOpen: Bool
    }

    /// Obsidian 설정(obsidian.json)에서 볼트 목록을 읽어
    /// 현재 열려 있는 볼트, 없으면 가장 최근에 쓴 볼트를 고른다.
    static func defaultVault() -> Vault? {
        let configURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/obsidian/obsidian.json")
        guard let data = try? Data(contentsOf: configURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let vaults = json["vaults"] as? [String: [String: Any]]
        else { return nil }

        let list: [Vault] = vaults.compactMap { _, value in
            guard let path = value["path"] as? String,
                  FileManager.default.fileExists(atPath: path)
            else { return nil }
            return Vault(
                name: URL(fileURLWithPath: path).lastPathComponent,
                path: path,
                ts: (value["ts"] as? Double) ?? 0,
                isOpen: (value["open"] as? Bool) ?? false
            )
        }
        return list.first(where: \.isOpen) ?? list.max { $0.ts < $1.ts }
    }

    /// 볼트 설정(app.json)의 첨부 파일 폴더. 지정이 없으면 볼트 루트.
    private static func attachmentFolder(vaultPath: String) -> URL {
        let vault = URL(fileURLWithPath: vaultPath)
        let appJSON = vault.appendingPathComponent(".obsidian/app.json")
        if let data = try? Data(contentsOf: appJSON),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let folder = json["attachmentFolderPath"] as? String,
           !folder.isEmpty, folder != "/", !folder.hasPrefix(".") {
            return vault.appendingPathComponent(folder)
        }
        return vault
    }

    /// 이미지를 볼트에 복사하고 메모 노트를 만든 뒤 Obsidian에서 연다.
    @discardableResult
    static func export(imageURL: URL, memo: CaptureMemoState) -> Bool {
        guard let vault = defaultVault() else {
            showAlert(
                "Obsidian 볼트를 찾을 수 없습니다",
                "Obsidian이 설치되어 있고 볼트를 한 번 이상 연 적이 있어야 합니다."
            )
            return false
        }
        let fm = FileManager.default

        // 1) 이미지를 첨부 폴더로 복사
        let attachDir = attachmentFolder(vaultPath: vault.path)
        try? fm.createDirectory(at: attachDir, withIntermediateDirectories: true)
        let imageDest = attachDir.appendingPathComponent(imageURL.lastPathComponent)
        if !fm.fileExists(atPath: imageDest.path) {
            do {
                try fm.copyItem(at: imageURL, to: imageDest)
            } catch {
                showAlert("이미지 복사 실패", error.localizedDescription)
                return false
            }
        }

        // 2) 제목 → 노트 이름, 태그 → frontmatter, 메모 → 본문
        let safeTitle = memo.title
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let noteName = safeTitle.isEmpty
            ? imageURL.deletingPathExtension().lastPathComponent
            : safeTitle
        let noteURL = URL(fileURLWithPath: vault.path)
            .appendingPathComponent(noteName + ".md")

        var content = ""
        if !memo.tags.isEmpty {
            content += "---\ntags:\n"
                + memo.tags.map { "  - \($0)" }.joined(separator: "\n")
                + "\n---\n\n"
        }
        content += "![[\(imageURL.lastPathComponent)]]\n"
        if !memo.memoText.isEmpty {
            content += "\n\(memo.memoText)\n"
        }

        do {
            if fm.fileExists(atPath: noteURL.path) {
                // 같은 이름의 노트가 있으면 덮어쓰지 않고 뒤에 덧붙인다
                let handle = try FileHandle(forWritingTo: noteURL)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: Data(("\n---\n\n" + content).utf8))
            } else {
                try content.write(to: noteURL, atomically: true, encoding: .utf8)
            }
        } catch {
            showAlert("노트 저장 실패", error.localizedDescription)
            return false
        }

        // 3) Obsidian에서 노트 열기
        var components = URLComponents(string: "obsidian://open")!
        components.queryItems = [
            URLQueryItem(name: "vault", value: vault.name),
            URLQueryItem(name: "file", value: noteName),
        ]
        if let url = components.url {
            NSWorkspace.shared.open(url)
        }
        return true
    }

    private static func showAlert(_ title: String, _ message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}
