import Foundation

/* 로딩 화면 '안내 보기' 사용 가이드
   - 지형을 불러오는 동안 로딩 화면의 [안내 보기] 버튼으로 상세 가이드를 열 수 있다(진행률 표시).
   - 가이드를 읽는 중에 지형 로딩이 끝나면 게임을 바로 시작하지 않고 기다렸다가, 가이드를 닫거나 [게임 시작]을 누르면 시작한다.
   ?noguide 로 끔. */
struct GTab { var id: String, n: String, i: String, h: () -> String }
#if os(iOS)
private let IOSDEV = true
#else
private let IOSDEV = false
#endif
private func K(_ t: String) -> String { return "<kbd>" + t + "</kbd>" }
private func KS(_ a: String...) -> String { return a.map { K($0) }.joined(separator: "<span class=\"gdp\">+</span>") }
private let IC: [String: String] = [
    "play": #"<path d="M8 5v14l11-7z"/>"#,
    "keys": #"<path d="M4 7h16a1 1 0 011 1v8a1 1 0 01-1 1H4a1 1 0 01-1-1V8a1 1 0 011-1zm2 2v2h2V9H6zm4 0v2h2V9h-2zm4 0v2h2V9h-2zM7 13v2h10v-2H7z"/>"#,
    "gauge": #"<path d="M12 4a9 9 0 00-9 9c0 2 .6 3.800 1.700 5.300h14.600A9 9 0 0012 4zm0 2a7 7 0 016.900 6h-2.100a5 5 0 00-9.600 0H5.100A7 7 0 0112 6zm1 3.500l3.500-2-2 3.500a2 2 0 11-1.500-1.500z"/>"#,
    "eng": #"<path d="M3 9h3V7h4v2h4l2-2h4v10h-4l-2-2h-4v2H6v-2H3V9z"/>"#,
    "radio": #"<path d="M12 3a9 9 0 00-9 9h2a7 7 0 0114 0h2a9 9 0 00-9-9zm0 4a5 5 0 00-5 5h2a3 3 0 016 0h2a5 5 0 00-5-5zm-1 6h2v8h-2z"/>"#,
    "warn": #"<path d="M12 2L1 21h22L12 2zm1 14h-2v-2h2v2zm0-4h-2V9h2v3z"/>"#,
    "coin": #"<path d="M12 2a10 10 0 100 20 10 10 0 000-20zm1 15v1h-2v-1.100c-1.200-.2-2.100-.9-2.300-2h1.800c.1.400.5.700 1.200.7.800 0 1.200-.3 1.200-.8 0-.5-.3-.7-1.500-1-1.600-.4-2.600-.9-2.600-2.400 0-1.100.8-1.900 2.100-2.100V7h2v1.100c1.100.2 1.900.9 2 2H13.600c-.1-.4-.4-.7-1.100-.7-.7 0-1.100.3-1.100.7 0 .5.4.6 1.500.9 1.400.4 2.600.9 2.600 2.500 0 1.200-.9 2-2.500 2.100z"/>"#,
    "bulb": #"<path d="M9 21h6v-1H9v1zm3-19a7 7 0 00-4 12.700V17h8v-2.300A7 7 0 0012 2z"/>"#]
private func ico(_ n: String) -> String { return "<svg viewBox=\"0 0 24 24\" width=\"18\" height=\"18\" fill=\"currentColor\">" + (IC[n] ?? "undefined") + "</svg>" }
private func kv(_ rows: [[String]]) -> String {
    var s = "<div class=\"gdk\">"; for r in rows { s += "<div><span>" + r[0] + "</span><p>" + r[1] + "</p></div>" }; return s + "</div>"
}
private func steps(_ a: [[String]]) -> String {
    var s = "<ol class=\"gds\">"; for r in a { s += "<li><b>" + r[0] + "</b><p>" + r[1] + "</p></li>" }; return s + "</ol>"
}
private func note(_ t: String, _ c: String = "") -> String { return "<div class=\"gdn " + c + "\">" + t + "</div>" }
private func card(_ h: String, _ b: String) -> String { return "<section class=\"gdc\"><h4>" + h + "</h4>" + b + "</section>" }

private let TABS: [GTab] = [

 GTab(id: "start", n: "빠른 시작", i: "play", h: { () -> String in return note("처음이라면 이 순서만 기억하세요. 이륙부터 착륙까지 한 번에 따라 해 볼 수 있어요.") +
  steps([
   ["브레이크 풀기","지상에서 "+K("B")+"로 브레이크를 풀어요. 화면 우하단 계기의 BRK 표시가 꺼지면 돼요."],
   ["스로틀 올리기",K("R")+" 키를 누르고 있거나 우하단 THROTTLE 슬라이더를 위(TO/GA) 쪽으로 올려요. "+K("F")+"는 내리기예요."],
   ["이륙","속도가 약 <b>145kt</b>가 되면 "+K("S")+" 또는 "+K("↓")+"로 기수를 천천히 들어요. 너무 급하게 들면 꼬리가 끌리거나 실속해요."],
   ["기어 올리기","땅에서 충분히 떨어지면 "+K("G")+"로 랜딩기어를 올려요. 우하단 GEAR 불빛이 꺼져요."],
   ["순항","이륙 후에는 "+K("P")+"로 오토파일럿을 켜요. 계기 아래 ALTITUDE · HEADING · SPEED 다이얼로 목표값을 정해요. (이륙 전에는 켤 수 없어요)"],
   ["착륙 접근","상단의 화살표를 따라 활주로에 정렬해요. 조건이 맞으면 "+K("I")+"로 자동 접근 모드를 쓸 수 있어요. 청록색 링을 따라 완만하게 내려와요."],
   ["착륙","기어("+K("G")+") · 플랩("+K("V")+")을 내리고 <b>100~140kt</b>, 하강률을 낮게 접지해요. 닿으면 "+K("B")+" 브레이크, 필요하면 "+K("N")+" 역추진(지상 전용)을 써요."]
  ]) +
  card("화면 오른쪽 아래 패널",kv([["THROTTLE","엔진 두 개를 각각 올리고 내려요. 위쪽 TO/GA는 이륙 추력, IDLE은 최소예요."],["FLAPS","0~3단계. 느리게 날 때(이륙·착륙)에 펼쳐요. 속도가 너무 빠르면 플랩 과속 경고가 떠요."],["GEAR","N(앞바퀴) · L · R(좌우 바퀴) 세 개가 모두 초록이면 기어가 내려가 고정된 거예요."]])) }),
 GTab(id: "keys", n: "조작법", i: "keys", h: { () -> String in return card("비행 조작",kv([[KS("S")+" / "+K("↓"),"기수 올림 (당기기)"],[KS("W")+" / "+K("↑"),"기수 내림 (밀기)"],[K("A")+" "+K("D"),"좌우 롤. 지상에서는 노즈휠 방향 전환(속도가 낮을수록 민첩)"],[K("Q")+" "+K("E"),"방향타(좌/우)"],[K("R")+" "+K("F"),"스로틀 올림 / 내림 (Shift · Ctrl도 가능)"],[K("[")+" "+K("]"),"트림 미세 조정"],["화면 드래그","조종간. 길게 끌수록 크게 조종돼요(3인칭·지상)"]])) +
  card("장치",kv([[K("G"),"랜딩기어 올림/내림"],[K("V"),"플랩 단계 변경"],[K("B"),"브레이크"],[K("N"),"역추진 (지상에서만, 세기는 스로틀로)"],[K("Z")+" "+K("Y"),"에어브레이크 단계 올림 / 한 단계 수납"],[K("T"),"안정화 보조 ON/OFF"],[K("P"),"오토파일럿 (이륙 후에만)"],[K("I"),"자동 접근 모드"],[K("K"),"엔진 시동/정지"],[K("J"),"연료 시스템 ON/OFF (OFF면 연료 무한)"]])) +
  card("화면 · 기타",kv([[K("C"),"시점 전환: 3인칭 추적 → 조종석 → 궤도"],[K("+")+" "+K("-"),"확대 / 축소 (마우스 휠 · 두 손가락 핀치도 가능)"],[K("Space"),"슬로모션 0.25x"],[K("M"),"소리 켜기/끄기"],[K("L"),"낮 · 저녁 · 밤 전환"],[K("O"),"조명 패널"],[K("H"),"조작 안내(요약) 열기/닫기"],["우클릭 드래그","조종석 시점에서 둘러보기 (터치는 두 손가락 드래그)"]])) +
  note("터치 기기: 화면 드래그로 조종하고, 두 손가락으로 줌해요. 상단의 <b>자이로</b> 버튼을 켜면 기기를 기울여 조종해요. 탭하면 켜고 끄고, 길게 누르면 지금 자세를 중립으로 다시 잡아요.") }),
 GTab(id: "inst", n: "계기 · 화면", i: "gauge", h: { () -> String in return card("Flight Deck 숫자",kv([["SPEED","대기속도 (kt)"],["ALT","고도 (ft)"],["V/S","수직 속도 (fpm). 음수면 하강"],["HDG","기수 방위 (°)"],["FUEL","남은 연료 (t)"],["G-FORCE","기체가 느끼는 하중 (예: 1.0G). 수평 비행은 1.0G, 기수를 당기면 올라가요. 2.2G를 넘거나 0.2G 아래면 주황, 3.5G를 넘거나 -1G 아래면 빨강으로 바뀌어요."]])) +
  card("PFD (주 비행 계기)","<p class=\"gdt\">인공 수평선, 속도·고도 테이프, 수직 속도, 방위가 한 화면에 있어요. 기체가 파괴되면 <b>NO SIGNAL</b>이 표시돼요. 그 전 단계로 날개나 엔진이 부서지면 우측 상태 패널과 경고 문구로 알려줘요.</p>") +
  card("상단 버튼",kv([["가이드","전원 · 엔진 시동 순서를 하이라이트로 안내해요"],["배치","패널을 끌어 옮기고 크기를 바꾸고 숨길 수 있어요(저장됨)"],["HUD · 계기","화면 표시를 간단히 하거나 계기를 접고 펼쳐요"],["걷기","지상에서 기체 밖을 걸어 다녀요"],["객실","객실 안으로 들어가요. 안에서는 소리가 먹먹하게 들려요"],["프리캠","자유 카메라로 기체 주변을 둘러봐요"],["빨리감기","시간을 2x · 4x로 빠르게 돌려요(순항 중 편해요)"],["가상 보드","MCDU·태블릿 등 조종석 장치"]])) +
  note("소리: 기체를 거칠게 조종하면 배경에 작게 <b>삐걱</b> 소리가 나고, 엔진 소리는 조금씩 달라져요.") }),
 GTab(id: "eng", n: "엔진 · 연료", i: "eng", h: { () -> String in return card("엔진 시동",steps([
   ["전원 확인","배터리와 APU 전원이 필요해요. 상단 <b>가이드</b> 버튼을 누르면 순서를 하이라이트로 알려 줘요."],
   ["시동",K("K")+"로 엔진을 시동하거나 정지해요. 시동에는 블리드 공급(APU 또는 반대편 엔진)이 필요해요."],
   ["이륙 설정","브레이크를 풀고 스로틀을 올리면 출발이에요."]])) +
  card("연료",kv([[K("J"),"연료 시스템 ON/OFF. OFF면 연료가 무한이에요"],["연료 보급","상단 「연료」 버튼으로 충전 한도를 정해요"],["연료차","게이트에서 연료차를 불러요(연료비 + 서비스비)"],["연료 구역","주황 기둥 구역은 자동 정렬 후 날개 아래 충전기가 연결돼요"]])) +
  note("연료가 바닥나면 엔진이 멈춰요. 무동력 활공으로 가까운 활주로를 찾으세요.","warn") }),
 GTab(id: "atc", n: "관제 (ATC)", i: "radio", h: { () -> String in return card("시작하기",steps([
   ["켜기","오른쪽 ATC 패널의 <b>OFF</b> 버튼을 눌러 <b>ON</b>으로 바꿔요. 지금 담당 관제소와 주파수가 보여요."],
   ["요청하기","패널의 요청 버튼을 누르거나, 입력창에 영어로 직접 써요 (예: <i>request taxi</i>). 입력하면 아래에 문장 제안이 떠요."],
   ["음성 입력","마이크 버튼을 누르고 영어로 말하면 인식된 문장이 입력되고, 바로 아래에 제안 항목이 떠요. 확인하고 전송을 누르세요."],
   ["복창","허가를 받으면 복창(Readback) 문장이 제안에 뜨고, 복창을 해야 허가가 확정돼요."]])) +
  card("비행 단계별 관제소","<div class=\"gdflow\"><span>GROUND</span><i>›</i><span>TOWER</span><i>›</i><span>DEPARTURE</span><i>›</i><span>CENTER</span><i>›</i><span>APPROACH</span><i>›</i><span>TOWER</span><i>›</i><span>GROUND</span></div><p class=\"gdt\">푸시백과 택싱은 GROUND, 이륙과 착륙 허가는 TOWER, 그 사이 구간은 담당 관제소가 이어받아요. 관제소를 바꿔야 할 때 이관 지시가 나오고, 주파수를 바꾸라고 하면 따라 하면 돼요.</p>") +
  card("알아두기",kv([["관제 허가 ≠ 자동 조종","허가가 나도 스로틀 · 이동 · 착륙은 직접 해야 해요."],["택싱 경로","허가를 받으면 지상에 초록 리본으로 택싱 경로가 표시돼요."],["음성 · 번역","패널에서 관제 음성 켜기/끄기, 한/EN 번역 표시, 현재 주파수 기록만 보기를 고를 수 있어요."],["통신 두절","기체가 파괴됐거나 수신 범위 밖이면 요청을 보내도 <b>----- NO RESPOND -----</b>만 표시돼요."]])) }),
 GTab(id: "emg", n: "비상 · 고장", i: "warn", h: { () -> String in return card("비상 절차",steps([["화재 경고","엔진 화재 경고가 뜨면 "+K("1")+" / "+K("2")+"로 해당 엔진의 연료 핸들을 당겨요."],["소화제","핸들을 당긴 뒤 "+K("3")+" / "+K("4")+"로 소화제를 써요. 불길이 약해지면 한 번 더 써야 할 수 있어요."],["마지막 수단",K("X")+"를 두 번 눌러 비상탈출해요. 조종사는 탈출하지만 기체는 추락해요."]])) +
  card("고장 체험 (연습용)",kv([[K("5")+" "+K("6"),"엔진 1 / 2 폭발"],[K("7")+" "+K("8"),"엔진 1 / 2 화재"],[K("9"),"꼬리날개 파괴"],[K("0")+" "+K("\\"),"좌 / 우 날개 파괴"],[K("'"),"동체 폭발"]])) +
  note("우측의 <b>기체 상태</b> 패널을 탭해도 같은 고장을 만들 수 있어요. 기체가 파괴되면 PFD에 NO SIGNAL이 뜨고 Flight deck 숫자가 모두 ---로 바뀌어요.","warn") }),
 GTab(id: "job", n: "임무 · 비용", i: "coin", h: { () -> String in return card("임무",steps([["탑승","청록색 기둥의 승강장에서 멈추면 승객이 타요."],["운항","목적지 공항까지 비행해요. 자유 비행에서는 정산이 없어요."],["하차 · 정산","목적지에 착륙하고 멈추면 승객이 내리고 운임 수입이 정산돼요."]])) +
  card("비용",kv([["착륙료","도착 공항 등급에 따라 달라요"],["게이트료","도착 게이트 사용료"],["서비스료","푸시백 · 승객 지상조업 · 케이터링 · 수하물이 정산서에 따로 표시돼요"],["케이터링","기본 $140 (대형 $300) + 승객 1명당 $9"],["수하물","기본 $90 (대형 $220) + 승객 1명당 $5"],["연료비","공항마다 $/kg이 달라요. 도시 가까운 대형 공항은 비싸요"]])) +
  note("좌측 패널 「공항 · 연료 시세」에서 거리, 방향, $/kg을 비교해 어디서 급유할지 정할 수 있어요.") }),
 GTab(id: "tip", n: "팁", i: "bulb", h: { () -> String in return card("알아두면 편한 것",kv([["안정화 보조 ("+K("T")+")","처음에는 켜 두면 기체가 덜 흔들려요."],["오토파일럿","순항에는 AP를 켜고 ALTITUDE · HEADING · SPEED만 정해 두세요. 빨리감기와 함께 쓰면 편해요."],["고도가 낮을 때","하강률(V/S)을 계속 확인하세요. 접지 때는 -300fpm 안쪽이 부드러워요."],["소리","게임을 시작하면 스피커 채널을 확보해요. 다른 창에 갔다 와도 다시 이어져요. <b>iPad · iPhone은 무음 모드(제어 센터의 벨 모양)를 꺼야 관제 음성이 나와요.</b>"]] + (IOSDEV ? [["음성 더 쓰기 (iPad · iPhone)","설정 → 손쉬운 사용 → 읽기 및 말하기 → 음성 → 영어 → 원하는 음성 → 다운로드(구름 아이콘). 음성을 많이 받아 둘수록 관제소마다 다른 목소리가 배정돼요. 다 받은 뒤 브라우저를 완전히 닫았다 다시 열고 새로고침하세요. <br><small>iPadOS 17·18에서는 「읽기 및 말하기」 대신 「말하기 콘텐츠」, 메뉴가 안 보이면 설정 검색창에 「음성」을 검색하세요.</small>"]] : []) + [["성능","주소 끝에 <code>?fps</code>를 붙이면 프레임 정보와 항목별 끄기 버튼이 보여요. 시작 메뉴의 '고사양 모드'를 켜면 후처리 품질이 높아져요."]])) +
  note("게임 중에도 위쪽 툴바의 「안내」 버튼이나 "+K("F1")+" 키로 다시 열 수 있어요(보는 동안 비행은 잠시 멈춰요). "+K("H")+"는 조작 안내 요약이에요.") })
]

private let guideCss = #"""

#gdBtn{margin-top:34px;display:inline-flex;align-items:center;gap:8px;padding:11px 22px;border-radius:999px;border:1px solid #7dd3fc99;background:linear-gradient(180deg,#0e2a3f,#0a1d2c);color:#e6f6ff;font:600 15px system-ui,sans-serif;letter-spacing:.02em;cursor:pointer;box-shadow:0 0 0 0 #7dd3fc55;animation:gdp 2.4s ease-out infinite}
#gdBtn:hover{background:linear-gradient(180deg,#123652,#0c2336)}#gdBtn svg{color:#7dd3fc}
@keyframes gdp{0%{box-shadow:0 0 0 0 #7dd3fc55}70%,100%{box-shadow:0 0 0 14px #7dd3fc00}}
#gdOv{position:fixed;inset:0;z-index:10050;display:none;align-items:center;justify-content:center;background:radial-gradient(ellipse at 50% 0,#0d2236f0,#03080dfa 70%);padding:max(12px,env(safe-area-inset-top)) 12px max(12px,env(safe-area-inset-bottom));color:#d7e6f2;font:14px/1.55 system-ui,-apple-system,"Segoe UI",sans-serif}
#gdOv.on,body.inmenu>#gdOv.on{display:flex;visibility:visible!important}
#gdBox{width:min(1000px,100%);height:min(86vh,820px);display:flex;flex-direction:column;border:1px solid #234257;border-radius:18px;background:linear-gradient(180deg,#0b1a27,#08131d);box-shadow:0 24px 80px #000a,inset 0 1px #ffffff12;overflow:hidden}
#gdHd{display:flex;align-items:center;gap:14px;padding:14px 18px;border-bottom:1px solid #1c3447;background:linear-gradient(180deg,#0f2536,#0b1c2a)}
#gdHd h3{margin:0;font-size:18px;letter-spacing:.02em;color:#fff}#gdHd small{display:block;color:#7fa8bf;font-size:12px;margin-top:1px}
#gdPg{margin-left:auto;display:flex;align-items:center;gap:9px;min-width:150px;max-width:260px;flex:1}
#gdPg .bar{flex:1;height:7px;border-radius:5px;background:#16293a;overflow:hidden}#gdPg .bar i{display:block;height:100%;width:0;background:linear-gradient(90deg,#38bdf8,#7dd3fc);border-radius:5px;transition:width .3s}
#gdPg span{font-size:12px;color:#9fc4d8;white-space:nowrap;font-variant-numeric:tabular-nums}#gdPg.ok .bar i{background:linear-gradient(90deg,#22c55e,#3ddc84)}#gdPg.ok span{color:#3ddc84}
#gdX{border:1px solid #2c4a60;background:#10263a;color:#cfe6f5;border-radius:10px;width:36px;height:36px;font-size:18px;cursor:pointer}#gdX:hover{background:#17344d}
#gdMn{flex:1;min-height:0;display:flex}
#gdNav{width:176px;flex:none;padding:12px 10px;border-right:1px solid #1c3447;overflow:auto;background:#09151f}
#gdNav button{display:flex;align-items:center;gap:10px;width:100%;margin:0 0 4px;padding:10px 12px;border:0;border-radius:10px;background:transparent;color:#9db8c9;font:600 14px system-ui,sans-serif;text-align:left;cursor:pointer}
#gdNav button svg{flex:none;opacity:.8}#gdNav button:hover{background:#10263a;color:#e6f6ff}#gdNav button.on{background:linear-gradient(90deg,#123a56,#0f2c42);color:#fff;box-shadow:inset 3px 0 #7dd3fc}#gdNav button.on svg{color:#7dd3fc;opacity:1}
#gdCt{flex:1;min-width:0;overflow:auto;padding:18px 22px 26px;-webkit-overflow-scrolling:touch;scroll-behavior:smooth}
#gdCt h2{margin:0 0 12px;font-size:21px;color:#fff;letter-spacing:.01em}
.gdc{margin:0 0 14px;padding:14px 16px 12px;border:1px solid #1f3a4f;border-radius:14px;background:linear-gradient(180deg,#0e2030,#0b1a27)}
.gdc h4{margin:0 0 10px;font-size:13px;letter-spacing:.12em;text-transform:uppercase;color:#7dd3fc}
.gdk{display:grid;grid-template-columns:repeat(auto-fill,minmax(250px,1fr));gap:6px 18px}
.gdk>div{display:flex;gap:11px;align-items:baseline;padding:6px 0;border-bottom:1px dashed #1c3447}
.gdk>div>span{flex:none;min-width:84px;font-weight:700;color:#e6f6ff;font-size:13px}.gdk p{margin:0;color:#b4c9d8}
.gdt{margin:0;color:#b4c9d8}
.gds{list-style:none;margin:0;padding:0;counter-reset:s}
.gds li{position:relative;padding:4px 0 12px 46px;counter-increment:s}
.gds li::before{content:counter(s);position:absolute;left:0;top:2px;width:30px;height:30px;border-radius:50%;background:linear-gradient(180deg,#1d5f8a,#134566);color:#fff;font:700 14px/30px system-ui;text-align:center;box-shadow:0 0 0 3px #0b1a27,0 0 0 4px #2b5a78}
.gds li::after{content:"";position:absolute;left:14px;top:34px;bottom:0;width:2px;background:linear-gradient(#2b5a78,#1a3447)}.gds li:last-child::after{display:none}.gds li:last-child{padding-bottom:4px}
.gds li>b{display:block;color:#fff;font-size:15px;margin-bottom:1px}.gds p{margin:0;color:#b4c9d8}
.gdn{margin:0 0 14px;padding:11px 14px;border-radius:12px;background:#0f2a3d;border:1px solid #21506b;border-left:4px solid #38bdf8;color:#cfe6f5}
.gdn.warn{background:#2a1f0c;border-color:#5a4210;border-left-color:#ffb020;color:#f2dfb8}
kbd{display:inline-block;min-width:24px;padding:1px 7px 2px;margin:0 1px;border:1px solid #3b5d75;border-bottom-width:3px;border-radius:7px;background:linear-gradient(180deg,#1a3347,#122638);color:#fff;font:600 12px/18px ui-monospace,SFMono-Regular,Menlo,monospace;text-align:center;box-shadow:0 1px 0 #000a}
.gdp{margin:0 2px;color:#5f7c90}code{padding:1px 6px;border-radius:6px;background:#10283a;color:#a8d8f0;font-size:12px}
.gdflow{display:flex;flex-wrap:wrap;align-items:center;gap:6px;margin:2px 0 10px}.gdflow span{padding:5px 11px;border-radius:999px;background:#12354d;border:1px solid #28607f;color:#e6f6ff;font:600 12px system-ui;letter-spacing:.04em}.gdflow i{color:#5f7c90;font-style:normal}
#gdFt{display:flex;align-items:center;gap:12px;padding:12px 18px;border-top:1px solid #1c3447;background:#0a1823}
#gdFt p{margin:0;flex:1;color:#7fa8bf;font-size:12.5px}
#gdGo{border:0;border-radius:11px;padding:11px 22px;background:linear-gradient(180deg,#2fa9ee,#1a79b4);color:#fff;font:700 15px system-ui;cursor:pointer;box-shadow:0 4px 18px #1a79b455}
#gdGo.ok{background:linear-gradient(180deg,#2ed573,#1ea35a);box-shadow:0 4px 18px #1ea35a66}
@media (max-width:720px){#gdBox{height:92vh;border-radius:14px}#gdMn{flex-direction:column}#gdNav{width:auto;display:flex;gap:4px;overflow-x:auto;border-right:0;border-bottom:1px solid #1c3447;padding:8px}#gdNav button{width:auto;white-space:nowrap;margin:0;padding:8px 12px}#gdNav button.on{box-shadow:inset 0 -3px #7dd3fc}#gdCt{padding:14px}#gdPg{display:none}.gdk{grid-template-columns:1fr}}
"""#

final class GUIDET {
    var tabs: [String] { return TABS.map { $0.id } }
    func open() { guideOpen() }
    func close() { guideClose() }
    func show(_ id: String) { guideShow(id) }
}
let GUIDE = GUIDET()
private var gdCur = "start", gdPending: (() -> Void)? = nil, gdIsOpen = false, gdSelfPaused = false
private var gdOv: El! = nil, gdNav: El! = nil, gdCt: El! = nil, gdPg: El! = nil, gdPb: El! = nil, gdPt: El! = nil, gdGo: El! = nil, gdFn: El! = nil, gdLd: El! = nil

func guideShow(_ id: String) {
    gdCur = id; let t = TABS.first(where: { $0.id == id }) ?? TABS[0]
    gdCt.innerHTML = "<h2>" + t.n + "</h2>" + t.h(); gdCt.scrollTop = 0
    for b in gdNav.children { _ = b.classList.toggle("on", b.dataset["t"] == t.id) }
}
private func guideSync() {
    let loading = !gdLd.hidden, tip = gid("loadTip")?.textContent ?? ""
    let m = rxExec("(\\d+)%", tip); let p: Double = m != nil ? mcNum(m![1] ?? "0") : 0
    if gdPending != nil { _ = gdPg.classList.toggle("ok", true); gdPb.style["width"] = "100%"; gdPt.textContent = "지형 준비 완료"; gdGo.textContent = "게임 시작"; _ = gdGo.classList.toggle("ok", true); gdFn.textContent = "지형 준비가 끝났어요. 다 읽었으면 게임을 시작하세요."; return }
    _ = gdPg.classList.toggle("ok", false); _ = gdGo.classList.toggle("ok", false); gdGo.textContent = "닫기"
    if loading { gdPb.style["width"] = jsNumberString(Swift.max(3, p)) + "%"; gdPt.textContent = "지형 생성 " + jsNumberString(p) + "%"; gdFn.textContent = "지형 불러오기는 계속 진행돼요. 닫아도 로딩은 멈추지 않아요." }
    else { gdPb.style["width"] = "100%"; gdPt.textContent = "준비됨"; gdFn.textContent = "언제든 닫고 비행을 시작할 수 있어요." }
}
func guideOpen() {
    gdIsOpen = true
    if gdLd.hidden && !PAUSE.on { PAUSE.toggle(); gdSelfPaused = PAUSE.on }
    gdOv.style["visibility"] = "visible"; _ = gdOv.classList.toggle("on", true); if gdCt.innerHTML.isEmpty { guideShow(gdCur) }; guideSync()
}
func guideClose() {
    gdIsOpen = false; _ = gdOv.classList.toggle("on", false)
    if gdSelfPaused && PAUSE.on { PAUSE.toggle() }
    gdSelfPaused = false
    if let f = gdPending { gdPending = nil; f() }
}

func ext61_initGuide() {
    if rxT("[?&]noguide", Query.search) { return }
    guard let ld = gid("load") else { return }
    gdLd = ld
    let st0 = document.createElement("style"); st0.textContent = guideCss
    document.head.appendChild(st0)
    /* ---- DOM ---- */
    let ov = document.createElement("div"); ov.id = "gdOv"; ov.setAttribute("role", "dialog"); ov.setAttribute("aria-label", "사용 가이드")
    var h = "<div id=\"gdBox\"><div id=\"gdHd\"><div><h3>FlightSim 사용 가이드</h3><small>지형을 불러오는 동안 읽어 보세요</small></div><div id=\"gdPg\"><div class=\"bar\"><i></i></div><span>지형 준비 중</span></div><button id=\"gdX\" aria-label=\"닫기\">&times;</button></div>"
    h += "<div id=\"gdMn\"><nav id=\"gdNav\"></nav><div id=\"gdCt\"></div></div><div id=\"gdFt\"><p id=\"gdFn\">지형 불러오기는 계속 진행돼요. 닫아도 로딩은 멈추지 않아요.</p><button id=\"gdGo\">닫기</button></div></div>"
    ov.innerHTML = h; document.body.appendChild(ov); gdOv = ov
    let nav = ov.querySelector("#gdNav")!, ct = ov.querySelector("#gdCt")!, pg = ov.querySelector("#gdPg")!, pb = pg.querySelector("i")!, pt = pg.querySelector("span")!, go = ov.querySelector("#gdGo")!, fn = ov.querySelector("#gdFn")!
    gdNav = nav; gdCt = ct; gdPg = pg; gdPb = pb; gdPt = pt; gdGo = go; gdFn = fn
    var ns = ""; for t in TABS { ns += "<button data-t=\"" + t.id + "\">" + ico(t.i) + "<span>" + t.n + "</span></button>" }
    nav.innerHTML = ns
    nav.addEventListener("click") { e in if let b = e.target?.closest("button"), let t = b.dataset["t"] { guideShow(t) } }

    let btn = document.createElement("button"); btn.id = "gdBtn"; btn.setAttribute("type", "button"); btn.innerHTML = ico("keys") + "<span>안내 보기</span>"
    if let spin = gid("spin"), spin.parentNode === ld { spin.after(btn) } else { ld.appendChild(btn) }

    btn.addEventListener("click") { _ in guideOpen() }
    ov.querySelector("#gdX")!.addEventListener("click") { _ in guideClose() }; go.addEventListener("click") { _ in guideClose() }
    addEventListener("keydown", capture: true) { e in if gdIsOpen && e.key == "Escape" { e.stopImmediatePropagation(); guideClose() } }

    /* 진행률: 로딩 문구(지형 생성 중… NN%)를 읽어 표시 */
    setInterval({ if gdIsOpen { guideSync() } }, 250)

    /* 가이드를 보는 중에 로딩이 끝나면 시작을 미룬다 */
    let m0 = menuStart
    menuStart = { free in
        if gdIsOpen && !ld.hidden { gdPending = { m0(free) }; guideSync(); return }
        m0(free)
    }
    // 게임 중에도: F1 키 또는 툴바 '안내' 버튼(열려 있는 동안 비행은 잠시 멈춘다)
    addEventListener("keydown", capture: true) { e in
        if e.code != "F1" { return }
        let t = e.target?.tagName; if t == "INPUT" || t == "TEXTAREA" { return }
        e.preventDefault(); e.stopImmediatePropagation(); if gdIsOpen { guideClose() } else { guideOpen() }
    }
    if let tb = gid("tb") {
        let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='#000' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><circle cx='12' cy='12' r='9'/><path d='M9.5 9.2a2.6 2.6 0 015 .9c0 1.7-2.5 2-2.5 3.6M12 17.2h.01'/></svg>"
        let s_ = document.createElement("style"); s_.textContent = "[data-ic=\"help\"]{--m:url(\"data:image/svg+xml," + encodeURIComponent(svg) + "\")}"; document.head.appendChild(s_)
        let b = document.createElement("button"); b.id = "tbgd"; b.setAttribute("type", "button"); b.dataset["ic"] = "help"; b.textContent = "안내"; b.title = "사용 안내 (F1)"; b.onclick = { _ in guideOpen() }
        tb.insertBefore(b, gid("tbzi"))
    }
}
