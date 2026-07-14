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
    /// 창 확장이 끝난 뒤에 메모 뷰를 넣어야 이미지 크기가 흔들리지 않는다.
    @State private var memoVisible = false
    @State private var memoText = ""
    @State private var tagInput = ""
    @State private var tags: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            imageView
            if memoVisible {
                memoSection
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(Self.shadowMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: pinned) { _, newValue in
            onPinChange(newValue)
        }
        .onChange(of: showMemo) { _, shown in
            if shown {
                // 1) 창을 먼저 확장하고 2) 끝난 뒤 메모 탭만 애니메이션으로 등장
                onMemoToggle(true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    withAnimation(.easeOut(duration: 0.18)) { memoVisible = true }
                }
            } else {
                // 닫을 때는 역순: 메모 탭을 먼저 접고 창을 줄인다
                withAnimation(.easeIn(duration: 0.15)) { memoVisible = false }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.17) {
                    onMemoToggle(false)
                }
            }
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

    /// 입력하면서 마크다운 문법이 바로 스타일링되는 라이브 에디터.
    private var memoEditor: some View {
        ZStack(alignment: .topLeading) {
            if memoText.isEmpty {
                Text("메모 입력… (마크다운 지원)")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 6)
                    .padding(.leading, 8)
                    .allowsHitTesting(false)
            }
            MarkdownTextEditor(text: $memoText)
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
    }

    private func addTag() {
        let tag = tagInput.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        tagInput = ""
        guard !tag.isEmpty, !tags.contains(tag) else { return }
        tags.append(tag)
    }
}
