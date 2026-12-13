// 원본 index.html + js/three-boot.mjs 의 로딩 순서를 그대로 재현하는 부트 시퀀스.
// (원본: <script type="text/x-later" data-src> 를 문서 순서대로 실행한 뒤 'sim-ready' 이벤트)
import Foundation

/// 한 번만 호출. 첫 실행에서 맵 크기를 물어야 하면 선택 화면만 띄우고 false.
/// TEMP-SKIP: 디버그용. FS_SKIP=lensflare,post 처럼 모듈 초기화를 건너뛴다
func fsSkip(_ k: String) -> Bool { return (ProcessInfo.processInfo.environment["FS_SKIP"] ?? "").contains(k) }

@discardableResult
func appBoot() -> Bool {
    // 1. index.html <body> 마크업
    for e in HTMLParser.parse(INDEX_BODY_HTML) { document.body.appendChild(e) }
    // 2. js/00-boot.js
    if boot00_needsMapChoice() { _ = boot00_mapChooser(); return false }
    // 3. js/core (01 ~ 09)
    core02_initScene(); core02_initTerrainAssets(); core02_initAirport(); core02_initSpots()
    core03_initGround(); core03_initDetail(); core03_initLandside(); core03_initExpand()
    core04_initFuel(); if !fsSkip("papi") { core04_initPapi() }; core04_initCity(); core04_initRoads(); core04_initRoadside(); core04_initRural()
    if !fsSkip("glow") { core04_initGlow() }; if !fsSkip("clouds") { core04_initClouds() }; core04_initShadowBlob(); core04_initParticles()
    core05_initTypes(); core05_initCustom(); core05_initApd()
    core06_init()
    core07_init()
    core08_initPointer()
    core09_initButtons()
    core09_initGroundOps()
    core09_initSvcHooks()
    core09_initAsysButton()
    core09_initInspect()
    core09_initGroundOpsUi()
    core09_initSvx()
    core09_initCatBagUi()
    core09_initGopsPad()
    core09_initAirportMap()
    core09_initLoop()
    core09_initTablet()
    core09_initMcduTutorial()
    core09_initAcPreview()
    // 4. js/02 ~ 06 (ATC / 경로)
    atc02_init(); atc03_init(); atc04_init(); atc05_init(); atc06_init()
    // 5. js/ext (index.html 의 순서)
    if !fsSkip("batch") { ext10_initDrawBatch() }; ext20_initPadOS(); ext30_initMcdu(); ext40_initWeather(); ext50_initModel(); ext51_initAirframe()
    ext52_initAcMerge(); ext53_initWreckFix(); ext55_initNoSignal(); ext56_initGForce(); ext57_initAudioFx(); ext58_initAtcFix()
    ext59_initAudioSession(); ext61_initGuide(); ext61b_initAeroPlus(); ext62_initPhysGuard(); ext63_initPause(); ext64_initHudCache()
    ext60_initTts(); ext65_initTtsDebug(); ext66_initSilentNotice(); ext67_initStructure(); ext68_initToolbar(); ext69_initStallDrop()
    ext70_initHighSpeed(); ext70b_initEnvelope(); ext74b_initAutoBrake(); ext74c_initCallouts(); ext74d_initGroundEffect(); ext74e_initToConfig()
    ext79_initCityLife(); ext71_initFlightExtra(); ext72_initUiPolish(); ext73_initLayout(); ext74_initLandAssist(); ext75_initAtcDrag()
    ext76_initPaxDiversion(); ext70_initEconomy(); ext78_initTexKtx(); if !fsSkip("trees") { ext80_initTrees() }; ext82_initPeople(); ext84b_initIfeScreens()
    CAB.ext84_initCabin(); ext86_initCockpitPlus(); ext87_initGroundWalk(); ext88nav_initNavFix(); ext88wt_initWindTunnel(); ext88ed_initAcEdit()
    ext90t_initTerrain(); ext90ap_initApconfig(); ext91_initFlightPhys()
    // js/vendor/qrgen.js, qrscan.js 는 Platform/QR.swift (초기화 없음)
    ext80_initNetLink(); ext81_initNetMirror(); ext82v_initNetView(); ext82a_initNetAtc(); ext82s_initNetSync(); ext83_initNetRoom()
    ext85c_initNetCtl(); ext85b_initNetCabin(); ext87_initNetMigrate(); ext88m_initNetMore()
    ext89s_initFlightSave(); ext89h_initHelpFind(); ext89w_initViewWarm()
    ext92_initOcean(); if !fsSkip("sky") { ext93_initSky() }; ext94_initGround(); ext96_initWorldExt(); ext96b_initWindsock()
    ext97_initVaporTrail(); ext97b_initWingVortex(); if !fsSkip("lensflare") { ext97c_initLensFlare() }; ext97d_initWetRunway(); ext97v_initCockpitView()
    if !fsSkip("runway") { ext98_initRunway() }; ext99_initA320(); ext99b_initA320ck(); ext99c_initViews(); ext99d_initSmooth(); if !fsSkip("lightpool") { ext99e_initLightpool() }; if !fsSkip("post") { ext95_initPost() }
    // 6. 로딩 완료
    window.dispatchEvent(Ev("sim-ready"))
    return true
}
