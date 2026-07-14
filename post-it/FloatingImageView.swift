import Combine
import SwiftUI

/// 패널의 키(포커스) 상태를 뷰에 전달하기 위한 관찰 객체.
final class FloatingFocusState: ObservableObject {
    @Published var isFocused = false
}

struct FloatingImageView: View {
    /// 드롭 섀도가 그려질 투명 여백. 패널 프레임 계산과 공유한다.
    static let shadowMargin: CGFloat = 32

    let image: NSImage
    @ObservedObject var focusState: FloatingFocusState
    let onClose: () -> Void
    let onCopy: () -> Void
    let onSave: () -> Void
    let onPreview: () -> Void
    let onPinChange: (Bool) -> Void

    @State private var pinned = true
    @State private var showMemo = false
    @State private var memoText = ""
    @State private var tagInput = ""
    @State private var tags: [String] = []

    var body: some View {
        imageView
            .padding(Self.shadowMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: pinned) { _, newValue in
                onPinChange(newValue)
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
            .overlay {
                if showMemo {
                    memoOverlay
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
            .contextMenu {
                Button("복사", systemImage: "doc.on.doc", action: onCopy)
                    .keyboardShortcut("c")
                Divider()
                Toggle(isOn: $pinned) {
                    Label("모든 데스크톱에서 고정", systemImage: "pin")
                }
                Button(showMemo ? "메모 닫기" : "메모 추가", systemImage: "note.text") {
                    withAnimation(.easeOut(duration: 0.15)) { showMemo.toggle() }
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

    /// 이미지 위에 옵시디언 스타일로 떠오르는 마크다운 메모 오버레이.
    private var memoOverlay: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("메모", systemImage: "note.text")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    withAnimation(.easeIn(duration: 0.12)) { showMemo = false }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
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
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .textBackgroundColor).opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.gray.opacity(0.3), lineWidth: 1)
            )
            TextField("태그 입력 후 return", text: $tagInput)
                .textFieldStyle(.roundedBorder)
                .onSubmit(addTag)
            if !tags.isEmpty {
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
                .frame(height: 24)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(.regularMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.gray.opacity(0.4), lineWidth: 1)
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
