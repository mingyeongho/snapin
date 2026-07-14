# FloatShot 설계 문서

날짜: 2026-07-14
상태: 승인됨

## 개요

화면을 캡처하면 캡처된 이미지가 플로팅 윈도우로 화면에 계속 떠 있고, 파일로 자동 저장되는 macOS 메뉴바 앱.

## 요구사항 (사용자 확정)

1. 메뉴바 상주 앱 (Dock 아이콘 없음)
2. ⇧⌘4 전역 단축키로 영역 캡처 — 앱이 단축키를 가로채 자체 캡처 실행 (시스템 기본 ⇧⌘4는 사용자가 시스템 설정에서 해제)
3. 캡처 이미지는 플로팅 윈도우로 표시:
   - 여러 장 동시 유지
   - 드래그 이동, 비율 유지 리사이즈
   - 항상 최상위, 모든 스페이스에서 표시
   - 호버 시 닫기(✕) 버튼
4. 자동 저장: `~/Desktop`에 PNG, macOS 기본 스크린샷과 유사한 파일명 (`스크린샷 2026-07-14 오후 3.24.15.png` 형식)
5. 메뉴바 메뉴: 영역 캡처 / 최근 캡처 목록(썸네일, 클릭 시 재플로팅) / 모든 플로팅 닫기 / 로그인 시 자동 실행 토글 / 종료

## 아키텍처

**기술 스택**: Swift 6 + SwiftUI `MenuBarExtra` + AppKit `NSPanel`, macOS 14+ 타깃.
**프로젝트 형태**: Swift Package(executable) + `.app` 번들 생성 빌드 스크립트. Xcode 프로젝트 없음.

### 캡처 방식 (2026-07-14 개정: 자체 선택 오버레이 + screencapture -R)

앱이 모든 화면에 어두운 선택 오버레이를 직접 띄워 드래그 영역을 좌표로 받고,
`/usr/sbin/screencapture -R<x,y,w,h> <경로>`로 그 영역만 캡처한다.
- 선택 영역 = 캡처 영역 = 플로팅 위치가 좌표 수준에서 정확히 일치 (핵심 요구사항)
- ESC 또는 드래그 없는 클릭으로 취소
- 화면 기록 권한은 첫 캡처 시 macOS가 자동 요청

이력: 최초에는 `screencapture -i`(네이티브 선택 UI) + 전역 마우스 추적으로 위치를 추정했으나,
스냅/보정에 의한 위치 오차가 있어 자체 오버레이 방식으로 교체.
트레이드오프: 스페이스바 윈도우 캡처 모드는 지원하지 않음.

### 컴포넌트

| 컴포넌트 | 책임 |
|---|---|
| `FloatShotApp` (SwiftUI `MenuBarExtra`) | 메뉴바 UI, 앱 수명주기 |
| `HotKeyManager` | Carbon `RegisterEventHotKey`로 ⇧⌘4 전역 등록 (접근성 권한 불필요) |
| `SelectionOverlayController` | 전 화면 선택 오버레이, 드래그 영역(Cocoa 전역 좌표) 반환 |
| `CoordinateConversion` | Cocoa↔CG 좌표 변환, 정수 반올림 (순수 로직) |
| `CaptureService` | `screencapture -R` 실행, 저장 경로/파일명 생성, 결과 반환 |
| `FloatingPanelController` | 캡처당 1개의 `NSPanel` 생성·관리 (floating level, canJoinAllSpaces, 드래그/리사이즈/닫기) |
| `RecentCapturesStore` | 최근 캡처 경로 목록 (최대 10개, 존재하지 않는 파일 자동 제거) |
| `LaunchAtLogin` | `SMAppService.mainApp`으로 로그인 자동 실행 토글 |

### 데이터 흐름

⇧⌘4 → `HotKeyManager` → `CaptureService.capture()` → PNG가 `~/Desktop`에 저장됨 → `RecentCapturesStore`에 추가 → `FloatingPanelController.show(파일경로)` → 화면에 플로팅.

## 에러 처리

- 캡처 취소(ESC): 파일 미생성 감지, 아무 동작 안 함
- 화면 기록 권한 거부: 캡처 결과 파일이 비정상일 때 안내 알림(시스템 설정 유도)
- 단축키 등록 실패(시스템 ⇧⌘4 활성 상태): 첫 실행 시 시스템 설정에서 기본 단축키 해제 안내

## 테스트

- 순수 로직(파일명 생성, RecentCapturesStore 관리)은 swift-testing 단위 테스트
- 캡처·플로팅·단축키는 GUI/권한 의존이라 수동 검증 (빌드 후 실제 실행)

## 최초 설정 (사용자 1회)

1. 시스템 설정 → 키보드 → 키보드 단축키 → 스크린샷 → "선택한 영역의 그림을 파일로 저장" (⇧⌘4) 해제
2. 첫 캡처 시 화면 기록 권한 허용
