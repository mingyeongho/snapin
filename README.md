# Snapin 📌

> snap(캡처)해서 pin(고정)한다 — Snapin.

화면을 캡처하면 **캡처한 바로 그 자리에** 이미지가 포스트잇처럼 떠 있는 macOS 메뉴바 앱.
참고 자료를 여러 장 띄워놓고 작업하거나, 캡처에 메모를 달아 Obsidian으로 보내는 용도로 만들었습니다.

## 주요 기능

### 캡처 & 플로팅
- **⇧⌘4** 전역 단축키로 영역 선택 캡처 (자체 선택 오버레이)
- 캡처한 위치·크기 **그대로** 플로팅 — 화면에서 그 부분을 떼어낸 느낌
- 여러 장 동시 유지, 드래그 이동, 비율 유지 리사이즈
- 항상 최상위 표시, 모든 데스크톱(스페이스)·전체화면 앱 위에서도 보임
- 포커스된 캡처는 진한 그림자로 구분되며, 새 캡처는 즉시 포커스를 받음
- ESC 또는 드래그 없는 클릭으로 캡처 취소

### 단축키 (플로팅 클릭 후)
| 키 | 동작 |
|---|---|
| ⌘C | 클립보드에 이미지 복사 |
| ⌘S | 저장 대화상자 (파일명·위치 선택) |
| Space | 미리보기(Preview) 앱으로 열기 |

한글 입력 상태에서도 동작합니다 (물리 키 코드 기반).

### 우클릭 컨텍스트 메뉴
- **복사** / **저장** / **미리보기 열기** / **닫기**
- **모든 데스크톱에서 고정** 토글 — 끄면 항상 위는 유지하되 현재 데스크톱에만 남음
- **메모 추가** — 캡처 옆에 400×400 메모 탭이 열림
- **Obsidian에 저장** — 캡처와 메모를 볼트로 내보내기

### 메모 탭
- 구성: **제목 / 태그 / 마크다운** 순
- 제목 기본값은 스크린샷 파일명이며, ⌘S 저장 시 기본 파일명과 연동
- 태그는 입력칸 안에서 토큰(칩)으로 표시 — return·쉼표로 추가, 백스페이스로 삭제
- 마크다운 라이브 에디터 — 입력과 동시에 헤딩·**굵게**·*기울임*·`코드`·리스트·링크 스타일링
- 캡처를 닫으면 메모 탭도 함께 닫힘

### Obsidian 연동
"Obsidian에 저장"을 누르면:

1. 설치된 Obsidian의 볼트를 자동 감지 (열려 있는 볼트 우선)
2. 첫 저장 시 볼트에 전용 폴더를 자동 생성:
   ```
   내볼트/
   └── Snapin/
       ├── <제목>.md          ← 태그(frontmatter) + 이미지 임베드 + 메모 본문
       └── attachments/
           └── <캡처>.png
   ```
3. 저장 직후 Obsidian에서 해당 노트를 엶

같은 이름의 노트가 있으면 덮어쓰지 않고 뒤에 덧붙입니다.

### 메뉴바 메뉴
- 영역 캡처 (⇧⌘4)
- 최근 캡처 10개 — 썸네일 표시, 클릭 시 재플로팅
- 모든 플로팅 닫기
- **자동 저장** 토글 — 켜면 캡처 즉시 데스크탑에 PNG 저장 (기본은 꺼짐: 캡처는 임시 보관, 저장은 수동)
- 로그인 시 자동 실행
- 종료

## 설치 & 빌드

요구 사항: macOS 14+ (개발은 macOS 26 기준), Xcode 26+

```bash
git clone https://github.com/mingyeongho/post-it.git
cd post-it
xcodebuild -project post-it.xcodeproj -scheme post-it -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/Snapin.app
```

Xcode에서 프로젝트를 열어 ▶ Run 해도 됩니다. (메뉴바에 이미 실행 중인 인스턴스가 있으면 먼저 종료하세요 — 중복 실행 방지 가드가 새 인스턴스를 종료시킵니다.)

### DMG 패키징

```bash
./scripts/make-dmg.sh   # → build/Snapin.dmg (Release 빌드 + 드래그 설치 레이아웃)
```

> ad-hoc 서명이라 다른 맥에서는 Gatekeeper가 실행을 막습니다. 받은 쪽에서 앱을 우클릭 → 열기로 1회 허용하거나, 정식 배포하려면 Apple 개발자 인증서 서명·공증이 필요합니다.

## 최초 설정 (1회)

1. **시스템 기본 ⇧⌘4 해제**: 시스템 설정 → 키보드 → 키보드 단축키… → 스크린샷 → "선택한 부분의 그림을 파일로 저장" 체크 해제
2. **화면 기록 권한**: 첫 캡처 시 요청이 뜨면 허용 후 앱 재시작

> 앱은 식별자 기반 designated requirement로 서명되어, 재빌드해도 화면 기록 권한이 유지됩니다 (`codesign-requirements.txt`).

## 저장 정책

- 기본: 캡처는 임시 폴더에만 보관 → 플로팅이 떠 있는 동안 최근 캡처에서 재열람 가능, 재부팅 시 사라질 수 있음
- 남기려면: ⌘S(위치·이름 선택 저장) / Obsidian에 저장 / 메뉴바 "자동 저장" 토글
- 파일명 형식: `스크린샷 2026-07-17 오전 2.51.02.png` (macOS 기본과 동일)

## 프로젝트 구조

```
post-it/                       # 소스 폴더 (저장소 이름은 개발 초기 명칭 유지)
├── SnapinApp.swift            # 앱 진입점, 메뉴바(MenuBarExtra), 온보딩
├── AppState.swift             # 캡처→저장→플로팅 흐름 조립
├── SelectionOverlay.swift     # 전 화면 영역 선택 오버레이
├── CaptureService.swift       # screencapture -R 실행, 데스크탑 저장
├── CoordinateConversion.swift # Cocoa↔CG 좌표 변환 (순수 로직)
├── ScreenshotNamer.swift      # macOS 형식 파일명 생성 (순수 로직)
├── RecentCapturesStore.swift  # 최근 캡처 목록 (순수 로직)
├── HotKeyManager.swift        # Carbon 전역 단축키 (⇧⌘4)
├── FloatingPanelManager.swift # 플로팅/메모 패널 생성·관리, 단축키 처리
├── FloatingImageView.swift    # 플로팅 이미지 뷰 (그림자·컨텍스트 메뉴)
├── MemoPanelView.swift        # 메모 탭 (제목/태그/마크다운)
├── MarkdownTextEditor.swift   # NSTextView 기반 라이브 마크다운 에디터
├── TagTokenField.swift        # NSTokenField 기반 태그 입력
└── ObsidianExporter.swift     # 볼트 감지, Snapin/ 폴더 규약, 노트 생성
```

설계·구현 계획 문서는 [docs/superpowers/](docs/superpowers/)에 있습니다.

## 알려진 한계

- 스페이스바 창 단위 캡처 모드는 지원하지 않음 (영역 드래그만)
- 메모·태그는 캡처가 떠 있는 동안만 유지 — 영속화는 Obsidian 내보내기로
- 이미지 주변 32pt의 투명 그림자 여백은 창의 일부라, 그 좁은 띠의 클릭은 아래 앱으로 전달되지 않음
- ad-hoc 서명이므로 다른 맥에 배포하려면 Apple 개발자 인증서 서명·공증이 필요

---

🤖 이 프로젝트는 [Claude Code](https://claude.com/claude-code)와의 바이브 코딩으로 만들어졌습니다.
