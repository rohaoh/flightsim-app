# FlightSim -> Swift/Metal 네이티브 변환 (Claude가 지켜야 할 것)

원본: github.com/rohaoh/flightsim (웹, three.js). 로컬 원본: `/home/user/flightsim` (읽기 전용 기준, 다시 클론하지 않는다).
백업본: `/home/user/work/flightsim-backup` (쓰기 금지). 변환 대상: 이 저장소(rohaoh/flightsim-app).

## 임무 (사용자 요청을 다듬은 것)
- 웹 시뮬레이터의 전체 코드(`js/core`, `js/ext`, `js/*.js`, `index.html`, `css`)를 **Swift 코드로 1:1 네이티브 변환**한다.
- WKWebView로 웹을 띄우는 방식은 금지. 렌더링은 **Metal**로 직접 한다.
- 내용을 바꾸지 않는다. 기능, 수치, 문구, 색, 로직, 순서, 확률, 상수 하나도 임의로 줄이거나 "개선"하지 않는다. 변환만 한다.
- 빠뜨리지 않는다. 지능을 떨어뜨리지 않고 천천히, 완전하게 옮긴다. 시간 제한 없음.
- Swift 파일만 저장소에 둔다 (xcodeproj, Package.swift 등 설정 파일 불필요). 셰이더는 Swift 문자열로 내장하고 `makeLibrary(source:)`로 컴파일한다. assets(glb/ktx2)는 저장소에 넣지 않고 번들 경로만 참조한다.
- 폴더로 나눠서 작성한다 (App / Engine / Core / ATC / Nav / Ext / UI / Platform ...). 형식은 바꿔도 되지만 `MIGRATION_PLAN.md`의 매핑 표를 항상 최신으로 유지한다.

## 결정 사항 (사용자가 초기에 답함)
- 플랫폼: iOS 17+ / iPadOS / macOS 멀티플랫폼 (SwiftUI + MetalKit). 테스트 기기 M1 맥북 에어, M4 아이패드.
- 렌더 엔진: three.js 대응 **Swift 미니 three 엔진을 Metal로 직접 작성**한다. 게임 코드는 three.js API를 거의 그대로 쓰는 형태로 옮긴다.
- vendor/네트워크: Apple 네이티브 대체 (QR=CoreImage/AVFoundation, glb=Swift 로더, KTX2=Swift 디코더, TTS=AVSpeechSynthesizer, 오디오=AVAudioEngine, P2P=Network.framework/MultipeerConnectivity로 같은 프로토콜 구조 유지).
- 캔버스 2D는 CoreGraphics 기반 `Canvas2D` 클래스로 같은 API를 흉내 낸다 (HUD, PFD, 계기판, 캔버스 텍스처 공용).
- localStorage -> UserDefaults 래퍼, DOM UI -> SwiftUI 화면 + 상태 모델.

## 작업 규칙
- 원본이 전역 변수/함수를 공유하므로 Swift도 모듈 수준 전역(또는 싱글턴)으로 같은 이름을 유지한다. `ext` 모듈의 함수 감싸기(monkey patch)는 클로저 변수(훅)로 같은 순서로 감싼다 (로드 순서는 index.html 의 순서를 따른다).
- 원본 주석(한국어)은 의미 있는 것은 그대로 옮긴다.
- 매 파일을 옮긴 뒤 문법 검사를 한다 (`swiftc -parse`가 있으면 사용, 없으면 가능한 도구로 검증). 가능한 한 `swiftc -typecheck`까지 시도한다.
- 커밋은 작은 단위로, 브랜치 이름은 항상 `claude-convert-coder`. 다른 브랜치를 허락 없이 만들지 않는다. PR 생성과 머지는 알아서 한다 (중간중간).
- 매 작업 단위마다 진행상황 리포트를 한국어로 한다. 이모지 금지. 답은 항상 한국어.
- 사용자에게 물을 것은 초기에 다 물었다. 사용자가 abort 하거나 변환이 완료되기 전에는 멈추지 않는다. 중간 보고만 하고 턴을 끝내지 않는다.
- 변환 완료 후에는 로컬 원본 웹 코드와 대조하며 모든 기능이 옮겨졌는지 철저히 확인한다 (함수/상수/문자열/DOM id 목록 대조 스크립트 포함).
- `MIGRATION_PLAN.md`의 진행 상황 표를 갱신하며 작업한다.

## 종료 조건
1. 사용자 abort
2. 변환 완료 (+ 원본과 대조 검증 완료)
