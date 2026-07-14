import Combine
import SwiftUI

/// 패널의 키(포커스) 상태를 뷰에 전달하기 위한 관찰 객체.
final class FloatingFocusState: ObservableObject {
    @Published var isFocused = false
}

struct FloatingImageView: View {
    /// 드롭 섀도가 그려질 투명 여백. 패널 프레임 계산과 공유한다.
    static let shadowMargin: CGFloat = 32
    /// 메모 영역이 차지하는 총 높이(VStack 간격 포함). 패널 확장량과 정확히 일치해야 한다.
    static let memoHeight: CGFloat = 150

    let image: NSImage
    @ObservedObject var focusState: FloatingFocusState
    let onClose: () -> Void
    let onCopy: () -> Void
    let onSave: () -> Void
    let onPreview: () -> Void
    let onPinChange: (Bool) -> Void
    let onMemoToggle: (Bool) -> Void

    @State private var pinned = true
    @State private var showMemo = false
    @State private var memoText = ""
    @State private var tagInput = ""
    @State private var tags: [String] = []
    @FocusState private var memoFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            imageView
            if showMemo {
                memoSection
            }
        }
        .padding(Self.shadowMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: pinned) { _, newValue in
            onPinChange(newValue)
        }
        .onChange(of: showMemo) { _, newValue in
            onMemoToggle(newValue)
        }
    }

    private var imageView: some View {
        Image(nsImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.gray.opacity(0.5), lineWidth: 1)
            )
            // box-shadow — focus: rgba(0,0,0,0.24) 0 3px 8px / not-focus: rgba(0,0,0,0.16) 0 1px 4px
            // .shadow 필터 대신 블러 도형을 직접 그려서 창 이동·닫기 시 아티팩트를 방지한다
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(.black.opacity(focusState.isFocused ? 0.24 : 0.16))
                    .blur(radius: focusState.isFocused ? 4 : 2)
                    .offset(y: focusState.isFocused ? 3 : 1)
            )
            .contextMenu {
                Button("복사", systemImage: "doc.on.doc", action: onCopy)
                    .keyboardShortcut("c")
                Divider()
                Toggle(isOn: $pinned) {
                    Label("모든 데스크톱에서 고정", systemImage: "pin")
                }
                Button(showMemo ? "메모 닫기" : "메모 추가", systemImage: "note.text") {
                    showMemo.toggle()
                }
                Divider()
                Button("저장", systemImage: "square.and.arrow.down", action: onSave)
                    .keyboardShortcut("s")
                Button("미리보기 열기", systemImage: "eye", action: onPreview)
                    .keyboardShortcut(.space, modifiers: [])
                Divider()
                Button("닫기", systemImage: "xmark", action: onClose)
            }
            .animation(.easeOut(duration: 0.12), value: focusState.isFocused)
            .gesture(WindowDragGesture())
    }

    private var memoSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            memoEditor
                .frame(maxHeight: .infinity)
            TextField("태그 입력 후 return", text: $tagInput)
                .textFieldStyle(.roundedBorder)
                .onSubmit(addTag)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(tags, id: \.self) { tag in
                        HStack(spacing: 3) {
                            Text("#\(tag)")
                                .font(.caption)
                            Button {
                                tags.removeAll { $0 == tag }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.gray.opacity(0.18)))
                    }
                }
            }
        }
        .padding(10)
        .frame(height: Self.memoHeight - 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(.regularMaterial))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.gray.opacity(0.5), lineWidth: 1)
        )
    }

    /// 편집 중에는 여러 줄 입력이 되는 에디터, 포커스가 벗어나면 마크다운 렌더링 표시.
    @ViewBuilder
    private var memoEditor: some View {
        if memoFocused || memoText.isEmpty {
            ZStack(alignment: .topLeading) {
                if memoText.isEmpty {
                    Text("메모 입력… (마크다운 지원)")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 5)
                        .padding(.leading, 6)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $memoText)
                    .font(.callout)
                    .scrollContentBackground(.hidden)
                    .focused($memoFocused)
            }
            .padding(2)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.gray.opacity(0.35), lineWidth: 1)
            )
        } else {
            ScrollView {
                Text(renderedMemo)
                    .font(.callout)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
            }
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .textBackgroundColor).opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.gray.opacity(0.25), lineWidth: 1)
            )
            .onTapGesture { memoFocused = true }
        }
    }

    /// 줄바꿈을 보존하는 인라인 마크다운(굵게·기울임·코드·링크) 렌더링.
    private var renderedMemo: AttributedString {
        (try? AttributedString(
            markdown: memoText,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        )) ?? AttributedString(memoText)
    }

    private func addTag() {
        let tag = tagInput.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        tagInput = ""
        guard !tag.isEmpty, !tags.contains(tag) else { return }
        tags.append(tag)
    }
}
