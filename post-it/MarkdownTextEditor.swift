import AppKit
import SwiftUI

/// 입력하면서 마크다운 문법이 즉시 스타일링되는 라이브 에디터.
/// 원문 텍스트는 그대로 유지하고 서식(굵게·기울임·코드·헤딩·리스트·링크)만 입힌다.
struct MarkdownTextEditor: NSViewRepresentable {
    @Binding var text: String
    /// true면 뷰가 창에 붙는 즉시 커서를 이 에디터로 가져온다.
    var autoFocus = false

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let textView = scroll.documentView as! NSTextView
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.font = Self.baseFont
        textView.textColor = .textColor
        textView.backgroundColor = .clear
        textView.textContainerInset = NSSize(width: 4, height: 6)
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.autohidesScrollers = true
        if autoFocus {
            // makeNSView 시점에는 아직 window가 없으므로 다음 런루프에서 포커스
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
            }
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let textView = scroll.documentView as? NSTextView else { return }
        if textView.string != text {
            textView.string = text
            Self.applyHighlighting(to: textView)
        }
    }

    static let baseFont = NSFont.systemFont(ofSize: 13)

    static func applyHighlighting(to textView: NSTextView) {
        guard let storage = textView.textStorage else { return }
        let full = NSRange(location: 0, length: storage.length)

        storage.beginEditing()
        storage.setAttributes(
            [.font: baseFont, .foregroundColor: NSColor.textColor],
            range: full
        )

        func style(_ pattern: String, _ apply: (NSRange) -> Void) {
            guard let regex = try? NSRegularExpression(
                pattern: pattern,
                options: [.anchorsMatchLines]
            ) else { return }
            regex.enumerateMatches(in: textView.string, range: full) { match, _, _ in
                if let match { apply(match.range) }
            }
        }

        // 헤딩: # ~ ###
        style("^#{1,3} .*$") { range in
            storage.addAttribute(.font, value: NSFont.boldSystemFont(ofSize: 15), range: range)
        }
        // 굵게: **텍스트**
        style("\\*\\*[^*\\n]+\\*\\*") { range in
            storage.addAttribute(.font, value: NSFont.boldSystemFont(ofSize: 13), range: range)
        }
        // 기울임: *텍스트* (굵게와 겹치지 않게)
        style("(?<!\\*)\\*[^*\\n]+\\*(?!\\*)") { range in
            let italic = NSFontManager.shared.convert(baseFont, toHaveTrait: .italicFontMask)
            storage.addAttribute(.font, value: italic, range: range)
        }
        // 인라인 코드: `텍스트`
        style("`[^`\\n]+`") { range in
            storage.addAttribute(
                .font,
                value: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
                range: range
            )
            storage.addAttribute(
                .backgroundColor,
                value: NSColor.gray.withAlphaComponent(0.16),
                range: range
            )
        }
        // 리스트 마커: - 또는 *
        style("^[-*] ") { range in
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: range)
        }
        // 링크: [텍스트](url)
        style("\\[[^\\]\\n]+\\]\\([^)\\n]+\\)") { range in
            storage.addAttribute(.foregroundColor, value: NSColor.linkColor, range: range)
        }

        storage.endEditing()
        textView.typingAttributes = [.font: baseFont, .foregroundColor: NSColor.textColor]
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        private let parent: MarkdownTextEditor

        init(_ parent: MarkdownTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            MarkdownTextEditor.applyHighlighting(to: textView)
        }

        /// Shift+Tab이면 이전 입력칸(태그 → 제목)으로 포커스를 넘긴다.
        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertBacktab(_:)) {
                textView.window?.selectPreviousKeyView(textView)
                return true
            }
            return false
        }
    }
}
