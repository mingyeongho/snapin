import Combine
import SwiftUI

/// 패널의 키(포커스) 상태를 뷰에 전달하기 위한 관찰 객체.
final class FloatingFocusState: ObservableObject {
    @Published var isFocused = false
}

struct FloatingImageView: View {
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
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                // 포커스된 캡처는 테두리를 진하게 + 안쪽 그림자로 뚜렷하게 구분
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(
                        .white.opacity(focusState.isFocused ? 0.95 : 0.25),
                        lineWidth: focusState.isFocused ? 2.5 : 1
                    )
                    .shadow(
                        color: .black.opacity(focusState.isFocused ? 0.8 : 0),
                        radius: focusState.isFocused ? 5 : 0
                    )
            )
            .animation(.easeOut(duration: 0.12), value: focusState.isFocused)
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
    }
}
