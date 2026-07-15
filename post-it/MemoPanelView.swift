import Combine
import SwiftUI

/// 캡처 한 장에 딸린 메모 데이터. 제목은 저장 시 파일명으로 쓰인다.
final class CaptureMemoState: ObservableObject {
    @Published var title: String
    @Published var tags: [String] = []
    @Published var memoText = ""
    @Published var isMemoOpen = false

    init(title: String) {
        self.title = title
    }
}

/// 캡처 옆에 열리는 메모 탭: 제목 / 태그 / 마크다운 순서.
struct MemoPanelView: View {
    @ObservedObject var state: CaptureMemoState
    let onClose: () -> Void

    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("메모", systemImage: "note.text")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())

            // 제목: 저장 시 노트·이미지 파일명으로 사용된다
            TextField("제목", text: $state.title)
                .textFieldStyle(.roundedBorder)
                .font(.headline)
                .focused($titleFocused)

            // 태그: 입력칸 안에서 토큰(칩)으로 표시된다
            TagTokenField(tags: $state.tags)

            // 마크다운
            ZStack(alignment: .topLeading) {
                if state.memoText.isEmpty {
                    Text("메모 입력… (마크다운 지원)")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 6)
                        .padding(.leading, 8)
                        .allowsHitTesting(false)
                }
                MarkdownTextEditor(text: $state.memoText)
            }
            .frame(maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .textBackgroundColor).opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.gray.opacity(0.3), lineWidth: 1)
            )
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(.regularMaterial))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.gray.opacity(0.4), lineWidth: 1)
        )
        .onAppear {
            // 메모 탭이 열리면 제목부터 입력할 수 있게 자동 포커스
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                titleFocused = true
            }
        }
    }
}
