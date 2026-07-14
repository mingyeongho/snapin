import CoreGraphics
import Foundation

enum CoordinateConversion {
    /// Cocoa 전역 좌표(원점: 주 화면 좌하단, y 위쪽)를
    /// CoreGraphics/screencapture 전역 좌표(원점: 주 화면 좌상단, y 아래쪽)로 변환한다.
    static func cgRect(fromCocoa rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryScreenHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    /// 캡처 영역과 패널 위치가 정확히 일치하도록 좌표를 정수로 반올림한다.
    static func rounded(_ rect: CGRect) -> CGRect {
        CGRect(
            x: rect.origin.x.rounded(),
            y: rect.origin.y.rounded(),
            width: rect.width.rounded(),
            height: rect.height.rounded()
        )
    }
}
