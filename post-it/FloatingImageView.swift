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

    @State private var hovering = false
    @State private var pinned = true

    var body: some View {
        Image(nsImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            // 1px 링 — focus: rgba(0,0,0,0.08) / not-focus: rgba(27,31,35,0.15)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(
                        focusState.isFocused
                            ? Color.black.opacity(0.08)
                            : Color(red: 27 / 255, green: 31 / 255, blue: 35 / 255).opacity(0.15),
                        lineWidth: 1
                    )
            )
            // 블러 그림자 — focus: rgba(0,0,0,0.05) 0 6px 24px / not-focus: rgba(0,0,0,0.02) 0 1px 3px
            .shadow(
                color: .black.opacity(focusState.isFocused ? 0.05 : 0.02),
                radius: focusState.isFocused ? 12 : 1.5,
                x: 0,
                y: focusState.isFocused ? 6 : 1
            )
            .overlay(alignment: .topTrailing) {
                if hovering {
                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(.white, .black.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                    .padding(6)
                }
            }
            .onHover { hovering = $0 }
            .onTapGesture(count: 2, perform: onClose)
            .contextMenu {
                Button("복사", systemImage: "doc.on.doc", action: onCopy)
                    .keyboardShortcut("c")
                Divider()
                Toggle(isOn: $pinned) {
                    Label("모든 데스크톱에서 고정", systemImage: "pin")
                }
                Divider()
                Button("저장", systemImage: "square.and.arrow.down", action: onSave)
                    .keyboardShortcut("s")
                Button("미리보기 열기", systemImage: "eye", action: onPreview)
                    .keyboardShortcut(.space, modifiers: [])
                Divider()
                Button("닫기", systemImage: "xmark", action: onClose)
            }
            .onChange(of: pinned) { _, newValue in
                onPinChange(newValue)
            }
            .animation(.easeOut(duration: 0.12), value: focusState.isFocused)
            .padding(Self.shadowMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
