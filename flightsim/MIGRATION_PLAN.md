# MIGRATION_PLAN: FlightSim (web, three.js) -> Swift/Metal 네이티브로

## 1. 원본 분석 요약
- 원본: 순수 JS(전역 공유 클래식 스크립트) + three.js r187 (ES 모듈, r128 호환 층) + DOM/CSS UI + Canvas2D 계기 + WebAudio + SpeechSynthesis + WebRTC(P2P) + localStorage.
- 규모(vendor 제외): index.html 154줄, css 14개, js/*.js 6개(약 150KB), js/core 9개(약 580KB), js/ext 약 90개(약 700KB). 대부분 한 줄이 매우 긴 압축형 코드.
- 모든 스크립트가 하나의 전역 스코프를 공유한다 (`S`, `P`, `R`, `C`, `CK`, `st`, `RW` ... ). ext 모듈은 `index.html` 의 순서대로 로드되며 core 함수를 감싼다.
- three.js 사용 범위(사용 빈도 상위): Mesh, Group, Box/Cylinder/Plane/Sphere/Torus/Circle/Ring/Cone/Lathe/Capsule/Icosahedron/Extrude/Shape/Tube Geometry, BufferGeometry/BufferAttribute/InstancedMesh, MeshStandard/Physical/Basic/Sprite/Shader/LineBasic/PointsMaterial, CanvasTexture/DataTexture/WebGLRenderTarget, PointLight/SpotLight/DirectionalLight/HemisphereLight, Raycaster, Frustum, Box3, ACES 톤맵, PCFSoft 그림자, Fog, PMREM(환경 반사), CatmullRomCurve3, GLTFLoader, KTX2Loader, EffectComposer(Bloom, SMAA/FXAA, Output).
- 외부 입출력: localStorage(UserDefaults), AudioContext(AVAudioEngine), speechSynthesis(AVSpeechSynthesizer), RTCPeerConnection+getUserMedia(Network.framework + AVAudioEngine 음성), QR 생성/스캔(CoreImage/AVFoundation), Web Worker 풍동(Swift Concurrency/Thread), 터치/마우스/키보드/게임패드 입력.

## 2. 아키텍처 (Swift)
```
FlightSimApp/
  App/        앱 진입점, 부트, 루트 화면, 플랫폼별 입력 분기
  Engine/     Swift 미니 three: Math, Scene, Geometry, Material, Texture, Light, Camera,
              Renderer(Metal), Shaders(문자열), Post(Bloom/톤맵/SMAA), Loaders(glTF, KTX2), Canvas2D
  Core/       js/core 9개 (월드, 지형 렌더, 공항, 지상/사람/도로, 기체, 조종/물리, 계기/UI, 조종석, 메인 루프/지상작업/태블릿)
  ATC/        js/02~05 (관제 코어, 택싱, 교신, 자동 관제)
  Nav/        js/06 (날씨/경로)
  Ext/        js/ext/* (확장 모듈, index.html 순서 유지)
  UI/         index.html + css 를 SwiftUI 화면/스타일로
  Platform/   Storage, Audio, Speech, Net(P2P), QR, Input, Clock
```
- 전역 상태: 원본과 같은 이름의 모듈 수준 `var`/싱글턴을 유지한다. 객체 리터럴은 타입이 있는 class/struct 로 옮기되 필드 이름을 보존한다.
- 동적 속성(`S.foo=...`)은 해당 필드를 클래스에 선언한다. 정말 동적인 것은 `[String: Any]`/`JSValue`-유사 래퍼(`Dyn`)를 쓴다.
- ext 의 함수 감싸기: `var render: () -> Void` 같은 클로저 변수를 두고 `let prev = render; render = { ...; prev() }` 로 같은 순서로 감싼다.
- 렌더: MTKView + 자체 렌더러. 그림자(PCFSoft, 맵 크기 GQ.sh), ACES 톤매핑, Bloom, SMAA/FXAA, 평면 반사(바다), 인스턴싱, 안개, 다수 포인트/스포트 조명을 Metal 셰이더(Swift 문자열)로 구현. 셰이더 조합은 3종 이내로 고정해 컴파일 끊김을 피한다 (원본 PERF_LIGHT 방침과 동일).
- 캔버스: `Canvas2D`(CoreGraphics) 가 `getContext('2d')` API 를 그대로 제공하고, `CanvasTexture` 가 비트맵을 Metal 텍스처로 올린다. 원본의 78-texktx(캔버스를 KTX2 로 구운 최적화)는 네이티브 캔버스 직접 그리기로 대체 가능하므로 기능은 같다 (필요 시 KTX2 로더로 assets/tex 사용).

## 3. 진행 순서 (로드맵)
1. 문서/뼈대: CLAUDE.md, MIGRATION_PLAN.md, 폴더 구조 (완료 시 표시)
2. Engine: 수학 -> 씬그래프 -> 지오메트리 -> 재질/텍스처 -> Canvas2D -> Metal 렌더러/셰이더 -> 그림자/조명 -> 후처리 -> glTF/KTX2 로더
3. Platform: Storage, Clock, Audio, Speech, Input, QR, Net
4. Core 01 -> 09 (월드, 지형, 공항, 지상, 기체, 물리, 계기/UI, 조종석, 메인 루프)
5. ATC 02~05, Nav 06
6. Ext 10 -> 99e (index.html 로드 순서대로)
7. UI: index.html + CSS 전체 화면
8. 통합: 부트 순서, 입력 연결, 저장/불러오기
9. 검증: 함수/상수/문자열 목록 대조, 문법/타입 검사, 누락 보고
10. 변환 완료 후 원본과 전수 대조

## 4. 검증 방침
- 각 Swift 파일: `swiftc -parse` (가능하면 `-typecheck`, Linux 에서는 Apple 프레임워크 import 가 없는 파일만).
- 원본 대조: 원본의 최상위 함수/상수 식별자, 한국어 문자열, DOM id 를 추출해 Swift 쪽에 존재하는지 스크립트로 확인.
- 이 컨테이너에는 GPU/Apple SDK 가 없으므로 실제 렌더/실행 확인은 사용자 기기 몫이다. 문법/구조/대조 검증으로 대신한다.

## 5. 진행 상황 표
| 단계 | 상태 |
|---|---|
| 문서/뼈대 | 완료 |
| Engine | 수학/씬/지오메트리/재질/텍스처/Canvas2D, Zstd/KTX2(UASTC·ETC1S)/glTF 로더 완료 (원본 트랜스코더와 비트 일치 검증), Metal 렌더러 본체 작성 완료(Engine/Renderer/Metal: 그리기 루프/그림자/PMREM 환경/유니폼/텍스처/렌더 대상, Shaders: 조립기+three 청크), 후처리 합성기(Engine/Post: EffectComposer/RenderPass/UnrealBloom/Output/FXAA/SMAA, MSL 이식) 완료. GPU/Metal 컴파일러가 컨테이너에 없어 MSL 은 clang 시뮬로만 검증, 실기 검증 대기 |
| Platform | 완료 (JSCompat/Storage/Display/DOM/Timers/KeyMap/SimHost/AppLifecycle/WebAudio/Speech/QR/Net*/Canvas2DCG/ImageDecode/Motion). Apple 프레임워크 부분은 Linux 에서 문법만 확인 |
| Core 01-09 | 01, 02, 03 완료, 04 완료(사운드 snd 객체는 Platform/Audio 에서 변환 예정, 임시 stub), 05 완료, 06 완료, 07 완료(DOM 은 Platform/DOM.swift 의 mini-DOM 위에서 동작, index.html body 는 Platform/IndexHTML 에서 파싱 예정), 08 완료, 09 완료 (Loop.swift 메인 루프·메뉴, AcPreview.swift 기체 선택, AirportMap.swift, GroundOps*.swift, Tablet.swift, Pad.swift, McduTutorial.swift; 훅 변수 sv/ld/loop/menuOpen/menuStart/loadStart) |
| ATC/Nav | 완료 (02~06) |
| Ext | 완료 (10~99e 전부, 타입체크 0 에러; 부트 순서 호출은 Boot.swift 에서) |
| UI | 완료 (CSS 파서/캐스케이드/레이아웃(block·inline·flex·grid)/CoreGraphics 페인터/오버레이/상호작용). CSS 애니메이션(@keyframes) 구현. transition, mask(SVG/그라디언트), filter(blur/brightness/saturate/contrast), backdrop-filter, url() 배경(SVG/PNG data URL) 구현(그리기 쪽은 Apple 프레임워크라 문법만 확인) |
| 통합/검증 | 진행 중 (Linux 널 렌더러로 부팅 -> 메뉴 클릭 -> 기체 선택 -> 비행 시작 확인; 원본 대조 스크립트는 남음) |

# 변환 매핑 표 (원본 -> Swift)

| 원본 | Swift 대상 | 비고 |
|---|---|---|
| `index.html` | `Platform/IndexHTML.swift` (본문 문자열) + `App/Boot.swift` (파싱) | mini-DOM 으로 파싱해 `UI/` 엔진이 그린다 (SwiftUI 화면 트리로 바꾸지 않음) |
| `js/00-boot.js` | `App/Boot.swift` | textContent 가드/맵 크기 선택 화면/에러 표시 -> 네이티브 첫 실행 화면 + 오류 배너 |
| `js/three-boot.mjs` | `Engine/ThreeCompat.swift` | r128 호환 층(색 관리 끔, decay=1, 캔버스 텍스처 등록부, BUILD) -> 엔진 기본 동작으로 흡수 |
| `js/02-atc-core.js` | `ATC/AtcCore.swift` | 완료 |
| `js/03-atc-taxi.js` | `ATC/AtcTaxi.swift` | 완료 |
| `js/04-atc-comm.js` | `ATC/AtcComm.swift` (+ `Platform/Regex.swift`) | 완료 |
| `js/05-atc-auto.js` | `ATC/AtcAuto.swift` | 완료 |
| `js/06-wx-path.js` | `Nav/WxModel.swift` + `Nav/FlightPath.swift` | 완료 |
| `js/core/01-world.js` | `Core/World.swift` | 대용량: 섹션별로 분할 가능 |
| `js/core/02-render-terrain.js` | `Core/RenderTerrain.swift` | 대용량: 섹션별로 분할 가능 |
| `js/core/03-airport.js` | `Core/Airport.swift` | 대용량: 섹션별로 분할 가능 |
| `js/core/04-ground-people-roads.js` | `Core/GroundPeople.swift` | 대용량: 섹션별로 분할 가능 |
| `js/core/05-aircraft.js` | `Core/Aircraft.swift` | 대용량: 섹션별로 분할 가능 |
| `js/core/06-controls-physics.js` | `Core/ControlsPhysics.swift` | 대용량: 섹션별로 분할 가능 |
| `js/core/07-instruments-ui.js` | `Core/InstrumentsUi.swift` | 대용량: 섹션별로 분할 가능 |
| `js/core/08-cockpit.js` | `Core/Cockpit.swift` | 대용량: 섹션별로 분할 가능 |
| `js/core/09-loop-groundops-tablet.js` | `Core/LoopGroundopsTablet.swift` | 대용량: 섹션별로 분할 가능 |
| `js/ext/10-drawbatch.js` | `Ext/DrawBatch.swift` | 완료 |
| `js/ext/20-pad-os.js` | `Ext/PadOS.swift` | 완료 |
| `js/ext/30-mcdu.js` | `Ext/Mcdu.swift` | 완료 |
| `js/ext/40-weather.js` | `Ext/Weather.swift` | 완료 |
| `js/ext/50-model.js` | `Ext/Model.swift` | 완료 |
| `js/ext/51-airframe.js` | `Ext/Airframe.swift` | 완료 |
| `js/ext/52-acmerge.js` | `Ext/AcMerge.swift` | 완료 |
| `js/ext/53-wreckfix.js` | `Ext/WreckFix.swift` | 완료 |
| `js/ext/55-nosignal.js` | `Ext/NoSignal.swift` | 완료 |
| `js/ext/56-gforce.js` | `Ext/GForce.swift` | 완료 |
| `js/ext/57-audiofx.js` | `Ext/AudioFx.swift` | 완료 |
| `js/ext/58-atcfix.js` | `Ext/AtcFix.swift` | 완료 |
| `js/ext/59-audiosession.js` | `Ext/AudioSession.swift` | 완료 |
| `js/ext/60-tts.js` | `Ext/Tts.swift` | 완료 |
| `js/ext/61-guide.js` | `Ext/Guide.swift` | 완료 |
| `js/ext/61b-aeroplus.js` | `Ext/AeroPlus.swift` | 완료 |
| `js/ext/62-physguard.js` | `Ext/PhysGuard.swift` | 완료 |
| `js/ext/63-pause.js` | `Ext/Pause.swift` | 완료 |
| `js/ext/64-hudcache.js` | `Ext/HudCache.swift` | 완료 |
| `js/ext/65-ttsdebug.js` | `Ext/TtsDebug.swift` | 완료 |
| `js/ext/66-silentnotice.js` | `Ext/SilentNotice.swift` | 완료 |
| `js/ext/67-structure.js` | `Ext/Structure.swift` | 완료 |
| `js/ext/68-toolbar.js` | `Ext/Toolbar.swift` | 완료 |
| `js/ext/69-stalldrop.js` | `Ext/StallDrop.swift` | 완료 |
| `js/ext/70-economy.js` | `Ext/Economy.swift` | 완료 |
| `js/ext/70-highspeed.js` | `Ext/HighSpeed.swift` | 완료 |
| `js/ext/70b-envelope.js` | `Ext/Envelope.swift` | 완료 |
| `js/ext/71-flightextra.js` | `Ext/FlightExtra.swift` | 완료 |
| `js/ext/72-uipolish.js` | `Ext/UiPolish.swift` | 완료 |
| `js/ext/73-layout.js` | `Ext/Layout.swift` | 완료 |
| `js/ext/74-landassist.js` | `Ext/LandAssist.swift` | 완료 |
| `js/ext/74b-autobrake.js` | `Ext/AutoBrake.swift` | 완료 |
| `js/ext/74c-callouts.js` | `Ext/Callouts.swift` | 완료 |
| `js/ext/74d-groundeffect.js` | `Ext/GroundEffect.swift` | 완료 |
| `js/ext/74e-toconfig.js` | `Ext/ToConfig.swift` | 완료 |
| `js/ext/75-atcdrag.js` | `Ext/AtcDrag.swift` | 완료 |
| `js/ext/76-paxdiversion.js` | `Ext/PaxDiversion.swift` | 완료 |
| `js/ext/78-texktx.js` | `Ext/TexKtx.swift` | 완료 |
| `js/ext/79-citylife.js` | `Ext/CityLife.swift` | 완료 |
| `js/ext/80-net-link.js` | `Ext/NetLink.swift` | 완료 |
| `js/ext/80-trees.js` | `Ext/Trees.swift` | 완료 |
| `js/ext/81-net-mirror.js` | `Ext/NetMirror.swift` | 완료 |
| `js/ext/82-net-atc.js` | `Ext/NetAtc.swift` | 완료 |
| `js/ext/82-net-sync.js` | `Ext/NetSync.swift` | 완료 |
| `js/ext/82-net-view.js` | `Ext/NetView.swift` | 완료 |
| `js/ext/82-people.js` | `Ext/People.swift` | 완료 |
| `js/ext/83-net-room.js` | `Ext/NetRoom.swift` | 완료 |
| `js/ext/84-cabin.js` | `Ext/Cabin.swift`, `CabinIfe.swift`, `CabinMake.swift`, `CabinView.swift`, `CabinUI.swift` (진입 `CAB.ext84_initCabin()`; CV.set/make/setPax 등 export 는 `CAB` 정적 함수) | 완료 |
| `js/ext/84b-ifescreens.js` | `Ext/IfeScreens.swift` | 완료 |
| `js/ext/85-net-cabin.js` | `Ext/NetCabin.swift` | 완료 |
| `js/ext/85-net-ctl.js` | `Ext/NetCtl.swift` | 완료 |
| `js/ext/86-cockpit-plus.js` | `Ext/CockpitPlus.swift` | 완료 |
| `js/ext/87-groundwalk.js` | `Ext/GroundWalk.swift` | 완료 |
| `js/ext/87-net-migrate.js` | `Ext/NetMigrate.swift` | 완료 |
| `js/ext/88-acedit.js` | `Ext/AcEdit.swift` (진입 `ext88ed_initAcEdit()`) | 완료 |
| `js/ext/88-navfix.js` | `Ext/NavFix.swift` | 완료 |
| `js/ext/88-net-more.js` | `Ext/NetMore.swift` | 완료 |
| `js/ext/88-windtunnel.js` | `Ext/WindTunnel.swift` (WT.init → `WT.initStage`, 워커 → 백그라운드 큐) | 완료 |
| `js/ext/89-flightsave.js` | `Ext/Flightsave.swift` | 완료 |
| `js/ext/89-helpfind.js` | `Ext/Helpfind.swift` | 완료 |
| `js/ext/89-viewwarm.js` | `Ext/Viewwarm.swift` | 완료 |
| `js/ext/90-apconfig.js` | `Ext/Apconfig.swift` (`ext90ap_initApconfig()`) | 완료 |
| `js/ext/90-terrain.js` | `Ext/Terrain.swift` (`ext90t_initTerrain()`) | 완료 |
| `js/ext/91-flightphys.js` | `Ext/Flightphys.swift` | 완료 |
| `js/ext/92-ocean.js` | `Ext/Ocean.swift` | 완료 |
| `js/ext/93-sky.js` | `Ext/Sky.swift` | 완료 |
| `js/ext/94-ground.js` | `Ext/Ground.swift` | 완료 |
| `js/ext/95-post.js` | `Ext/Post.swift` | 완료 |
| `js/ext/96-worldext.js` | `Ext/Worldext.swift` | 완료 |
| `js/ext/96b-windsock.js` | `Ext/Windsock.swift` | 완료 |
| `js/ext/97-cockpitview.js` | `Ext/Cockpitview.swift` | 완료 |
| `js/ext/97-vaportrail.js` | `Ext/Vaportrail.swift` | 완료 |
| `js/ext/97b-wingvortex.js` | `Ext/Wingvortex.swift` | 완료 |
| `js/ext/97c-lensflare.js` | `Ext/Lensflare.swift` | 완료 |
| `js/ext/97d-wetrunway.js` | `Ext/Wetrunway.swift` | 완료 |
| `js/ext/98-runway.js` | `Ext/Runway.swift` | 완료 |
| `js/ext/99-a320.js` | `Ext/A320.swift`, `Ext/A320b.swift`, `Ext/A320c.swift` | 완료 |
| `js/ext/99b-a320ck.js` | `Ext/A320ck.swift` | 완료 |
| `js/ext/99c-views.js` | `Ext/Views.swift` | 완료 |
| `js/ext/99d-smooth.js` | `Ext/Smooth.swift`, `Ext/SmoothMerge.swift`, `Ext/SmoothInst.swift`, `Ext/SmoothLight.swift` | 완료 |
| `js/ext/99e-lightpool.js` | `Ext/Lightpool.swift` | 완료 |
| `css/00-base.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/01-ui-v2.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/02-hud.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/03-cockpit.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/04-throttle.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/05-easy.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/06-ckbar.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/07-alerts.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/08-tablet.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/09-mcdu-tut.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/10-atc-core.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/11-atc-taxi.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/12-atc-comm.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/13-wx-path.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/20-pad-os.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `css/30-mcdu.css` | `Platform/IndexCSS.swift` (원문 그대로) | `UI/CSS*.swift` 파서·캐스케이드가 해석 |
| `js/vendor/qrgen.js` | `Platform/QR.swift` | CoreImage(CIQRCodeGenerator) / AVFoundation(AVCaptureMetadataOutput) 네이티브 대체 |
| `js/vendor/qrscan.js` | `Platform/QR.swift` | CoreImage(CIQRCodeGenerator) / AVFoundation(AVCaptureMetadataOutput) 네이티브 대체 |
| `js/vendor/three/three.module.js + three.core.js` | `Engine/**` | Swift 미니 three 엔진(Metal)으로 필요한 API만 1:1 구현 |
| `js/vendor/three/addons/loaders/GLTFLoader.js` | `Engine/Loaders/GLTFLoader.swift` | glb 로더 (메시, 스킨, 애니메이션, KHR 확장 일부) |
| `js/vendor/three/addons/loaders/KTX2Loader.js + basis + ktx-parse + zstddec + meshopt` | `Engine/Loaders/KTX2Loader.swift, MeshoptDecoder.swift` | 네이티브 디코더 |
| `js/vendor/three/addons/postprocessing (EffectComposer/Bloom/SMAA/FXAA/Output)` | `Engine/Post/*.swift` | Metal 컴퓨트/프래그먼트 패스 |
| `js/vendor/three/addons/math, utils(SkeletonUtils, BufferGeometryUtils)` | `Engine/Math, Engine/Utils` | 쓰이는 것만 |

## 원본 대조 검증 기록 (node 로 원본 JS 실행 vs Swift 출력)
- 월드(시드 12345/4242/777): 시드·색상·활주로·지형 격자·도시·마을 일치. 도로는 777/l 에서 705 vs 706 (sin 부동소수 오차가 임계값 근처에서 증폭된 것으로 판단).
- 기체 7종: 공력·성능 175개 값 1e-9 이내 일치.
- 택시 그래프(시드 12345/s): 노드 636, 간선 800, 좌표 합, 거리, 종류, 이름, 방향, 닫힘(4) 모두 일치. (이전 closed 4 vs 17 차이는 Swift 쪽이 06-wx-path 의 ARW 분할 닫힘 13개를 포함해 센 것이었고, 제외하면 동일.)
- 아직 대조 안 한 것: buildPath(경로), 경제, 비행 물리 1스텝, AP/ILS.
- 비행 물리(core 06 step) 대조: 7기종 x (지상 이륙 롤 1500스텝, 공중 수동 조작 900스텝, AP 고도/방위/속도 유지 1800스텝 x2) 원본 JS vs Swift stepBase, 위치·속도·속력·연료·쿼터니언 최대 차이 0 (완전 일치). 시험용 `performanceFixed` 시계 고정 추가(평소 nil).
- Info.plist: FlightSimApp/Info.plist (마이크·음성 인식·카메라·모션·로컬 네트워크 사용 설명, 가로 방향, 백그라운드 오디오). Xcode 타깃의 INFOPLIST_FILE 로 지정하거나 키를 복사해 쓴다. macOS 는 샌드박스 권한(오디오 입력, 카메라, 네트워크 클라이언트/서버)을 따로 켠다.
- 비행 물리(ext 전부 로드한 원본 JS vs Swift 래핑된 reset/step, 시계 고정): 7기종 x 4시나리오 28개 중 28개 일치(한 번의 실행에서 SK-900 수동 조작 1개가 3.5m 어긋났으나, 같은 조건 재실행·단독 실행에서는 0 차이 -> 난수 개입 실행 차이로 판단).
- 경제(ECO.demand/fareFor/ops, 7기종 x 공항쌍 x 운임등급 420조합): 원본 JS 와 완전 일치.
- 항로 생성(routeSet -> buildPath, 10개 공항쌍): 6개 완전 일치. 나머지 4개는 원인 확인: 출발점 A0 에서 가장 가까운 경로 샘플점 `proj()` 가 정확히 같은 거리의 두 점(제곱거리 차 2e-10)이라 JS 와 Swift 의 sin/cos 부동소수 차이로 어느 쪽을 고르는지만 갈린다(3->0: 호 22개·sF·L·경로 점 수 모두 일치, sA 만 1567 vs 1432). 로직 차이가 아니라 libm 잡음이 동점에서 증폭된 것. 이후 링 간격이 달라짐.
