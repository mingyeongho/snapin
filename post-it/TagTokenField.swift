import AppKit
import SwiftUI

/// 입력칸 안에서 태그가 토큰(칩)으로 표시되는 필드.
/// return·쉼표로 토큰이 만들어지고 백스페이스로 지워진다.
struct TagTokenField: NSViewRepresentable {
    @Binding var tags: [String]

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSTokenField {
        let field = NSTokenField()
        field.delegate = context.coordinator
        field.placeholderString = "태그 입력 후 return"
        field.tokenizingCharacterSet = CharacterSet(charactersIn: ",")
        field.font = .systemFont(ofSize: 12)
        field.objectValue = tags
        return field
    }

    func updateNSView(_ field: NSTokenField, context: Context) {
        // 편집 중에는 외부 갱신으로 입력을 방해하지 않는다
        guard field.currentEditor() == nil else { return }
        if (field.objectValue as? [String]) != tags {
            field.objectValue = tags
        }
    }

    final class Coordinator: NSObject, NSTokenFieldDelegate {
        private let parent: TagTokenField

        init(_ parent: TagTokenField) {
            self.parent = parent
        }

        func controlTextDidChange(_ notification: Notification) {
            sync(notification)
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            sync(notification)
        }

        private func sync(_ notification: Notification) {
            guard let field = notification.object as? NSTokenField else { return }
            let items = (field.objectValue as? [Any])?.compactMap { $0 as? String } ?? []
            var seen = Set<String>()
            parent.tags = items
                .map {
                    $0.trimmingCharacters(in: .whitespacesAndNewlines)
                        .replacingOccurrences(of: "#", with: "")
                }
                .filter { !$0.isEmpty && seen.insert($0).inserted }
        }
    }
}
