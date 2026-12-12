// index.html 의 <body> 마크업 (스크립트 태그 제외). 부팅 시 document.body 로 파싱한다.
import Foundation

let INDEX_BODY_HTML = #"""
<div id="boot">FLIGHTSIM · 세계 생성 중…</div><div id="tp"></div>
<div id="v"></div><canvas id="hudc"></canvas><div id="eb"><b>배치 편집</b> · 끌어서 이동, 노란 ● 로 크기<br><span id="ebl"></span><br><label>HUD 크기 <input id="hs" type="range" min="60" max="180" value="100"></label><button id="hcb">HUD 색</button> <button id="ebr">초기화</button> <button id="ebd">완료</button></div><div id="v0" style="display:none"></div><div id="cp"></div><div id="sm"></div><div id="al"></div><div id="tt"></div>
<div id="nav"><svg id="na" viewBox="0 0 24 24"><path fill="currentColor" d="M12 2L19 21L12 17L5 21Z"/></svg><span id="nt"></span><button id="nsw">전환</button></div>
<link rel="stylesheet" href="css/06-ckbar.css"><div id="ckb"><button data-f="gear">기어</button><button data-f="flap">플랩</button><button data-f="spl" id="vbSpl">에어브레이크 0/3</button><button data-f="splm">브레이크 −</button><button data-f="ap">A/P</button><button data-f="nav">DCT</button><button data-f="lnav">LNAV</button><button data-f="aland">자동착륙</button><button data-f="e0">엔진1</button><button data-f="e1">엔진2</button><button data-f="fuel">연료</button><button data-f="sky">조명</button><button data-f="ltq">기체등</button><button data-f="wiper">와이퍼</button><button data-f="mute">음소거</button><button data-f="ctr">시점 중앙</button><button data-f="aU">고도 ＋</button><button data-f="aD">고도 －</button><button data-f="hL">방향 −</button><button data-f="hR">방향 +</button><button data-f="sU">속도 ＋</button><button data-f="sD">속도 －</button></div><link rel="stylesheet" href="css/07-alerts.css"><div id="fcp" style="display:none;position:fixed;left:calc(var(--sl) + 8px);top:52%;z-index:7;grid-template-columns:repeat(3,54px);gap:5px;touch-action:none"><button data-k="u" data-s="1">▲상승</button><button data-k="f" data-s="1">전진</button><button data-k="u" data-s="-1">▼하강</button><button data-k="r" data-s="-1" data-ic="left"></button><button data-k="f" data-s="-1">후진</button><button data-k="r" data-s="1" data-ic="right"></button></div><div id="mi"><div id="miT"></div><button id="miBd" style="display:none">탑승 승인</button></div><div id="tb"><button id="tbc" class="keep" title="메뉴 접기/펼치기">▲</button><button id="tbmain" class="keep" title="메인 화면으로 (두 번 누르기)">메인</button><button id="tbmo" class="keep" title="보유 금액 · 눌러서 저장">$0</button><button id="tbe" title="HUD/패널 배치 편집">배치</button><button id="tbu" title="진짜 HUD 모드 (U)">HUD</button><button id="tbr" title="새 랜덤 지형"></button><button id="tbm"></button><button id="tbs"></button><button id="tbp">계기</button><button id="tbl" title="기체 조명 패널 (O)">기체등</button><button id="gyroBtn" title="시점 3에서 기울여 조종">자이로 OFF</button><button id="tbzi" title="확대 (+)">＋</button><button id="tbzo" title="축소 (−)">－</button><button id="tbf" title="자유 시점">프리캠</button><button id="tbv">PC</button><button id="tbt" title="Flight Pad — 비행 예약 · 지상조업">Flight Pad</button><button id="tbh">?</button></div>
<div id="L" class="pn"></div><div id="Rt" class="pn"></div>
<section id="cockpit">
 <div id="cockpitHead"><span>FLIGHT DECK <small>PRIMARY FLIGHT DISPLAY</small></span><span class="hb"><button id="pfdOnly" title="PFD 화면만 보기">PFD만</button><button id="foldPfd" data-ic="tdn" aria-expanded="true">접기</button></span></div>
 <div id="bigR"><div><small>SPEED</small><b id="bSpd">0</b><i>kt</i></div><div><small>ALT</small><b id="bAlt">0</b><i>ft</i></div><div><small>V/S</small><b id="bVs">0</b><i>fpm</i></div><div><small>HDG</small><b id="bHdg">000</b><i>°</i></div><div><small>FUEL</small><b id="bFu">0</b><i>t</i></div></div>
 <div id="cockpitBody">
  <canvas id="pfd" width="1320" height="630"></canvas>
  <div id="apDeck">
   <div class="apTitle">AUTOPILOT <b id="apState">STANDBY</b></div>
   <button id="apToggle">AP ENGAGE</button>
   <div class="apGroup"><label>ALTITUDE <b id="apAlt">—</b></label><button data-ap="a:-500">−500</button><button data-ap="a:500">+500</button></div>
   <div class="apGroup"><label>HEADING <b id="apHdg">—</b></label><button data-ap="h:-10">−10°</button><button data-ap="h:10">+10°</button><button id="apRoute">NAV</button></div>
   <div class="apGroup"><label>SPEED <b id="apSpd">—</b></label><button data-ap="s:-10">−10 kt</button><button data-ap="s:10">+10 kt</button></div>
  </div>
 </div>
</section>
<div id="thr"><div class="pd">
<div class="pc"><div class="pt">THROTTLE <b id="tv">0</b>%</div><div class="pq" id="tq"><div class="sc"><i style="top:0">TO/GA</i><i style="top:50%">HALF</i><i style="top:100%">IDLE</i></div><div class="sl" style="left:19px"></div><div class="sl" style="left:51px"></div><div id="tbar" style="left:12px"></div><div class="lv tl" id="t0" style="left:10px"></div><div class="lv tl" id="t1" style="left:42px"></div></div></div>
<div class="pc"><div class="pt">FLAPS</div><div class="pq" id="fq"><div class="sc fs"><i style="top:0">3</i><i style="top:33.3%">2</i><i style="top:66.6%">1</i><i style="top:100%">0</i></div><div class="sl" style="left:12px"></div><div class="lv fl" id="fh" style="left:3px"></div></div></div>
<div class="pc"><div class="pt">GEAR</div><div class="pq" id="gq"><div class="sl" style="left:14px"></div><div class="lv gl" id="gh" style="left:7px"><span></span></div><div class="gs"><div><u id="gl0"></u>N</div><div><u id="gl1"></u>L</div><div><u id="gl2"></u>R</div></div></div></div>
</div></div>
<div id="msg"><div><h2 id="mh"></h2><p id="mt"></p><div id="ms"><div>접지 하강률<b id="s1">-</b></div><div>최고 고도<b id="s2">-</b></div><div>기체 상태<b id="s3">-</b></div></div>
<button id="r1">활주로에서 다시</button> <button id="r2">공중에서 다시</button> <button id="rm">메인 메뉴</button> <button id="r0">닫기(잔해 보기)</button></div></div>
<div id="menu"><div id="logo"><h1>Flight<span>Sim</span></h1><div id="trail"><i><svg viewBox="0 0 24 24" width="1em" height="1em" fill="currentColor" style="transform:rotate(90deg);vertical-align:-.12em"><path d="M21 16v-2l-8-5V3.5a1.5 1.5 0 00-3 0V9l-8 5v2l8-2.5V19l-2 1.5V22l3.5-1 3.5 1v-1.5L13 19v-5.5z"/></svg></i></div><p>AIRLINE PILOT SIMULATOR</p></div>
<div data-pg="home"><label>맵 크기<select id="mMap"><option value="s">소형</option><option value="m">중형</option><option value="l">대형 (증설)</option></select></label><label>그래픽 (맵 해상도 포함)<select id="mGfx"><option value="low">낮음</option><option value="mid">보통</option><option value="high">높음</option></select></label><button data-go="free">자유 비행</button><button data-go="pax">승객 수송</button></div>
<div data-pg="free" hidden><label>시작 공항<select id="mFree"></select></label><label>시작 위치<select id="mSt"><option value="rwy">활주로</option><option value="air">공중</option><option value="gate">게이트</option></select></label><label id="mGl">게이트<select id="mG"></select></label><button id="mGoF">비행 시작</button><button data-go="home">뒤로</button></div>
<div data-pg="pax" hidden><label>출발 공항<select id="mDep"></select></label><label>시작 위치<select id="pSt"><option value="rwy">활주로</option><option value="air">공중</option><option value="gate">게이트</option></select></label><label id="pGl">게이트<select id="pG"></select></label><label>도착 공항<select id="mDst"></select></label><label>도착 게이트<select id="pG2"></select></label><label>안내 링<select id="mRing"><option value="2">경로 + 진입 링</option><option value="1">진입 링만</option><option value="0">끔</option></select></label><button id="mGoP">비행 시작</button><button data-go="home">뒤로</button></div><div id="acp" hidden><div id="acL"></div><div id="acR"><div id="acV"><canvas id="acC"></canvas><small>드래그: 회전 · 휠: 확대/축소</small></div><div id="acI"></div><div id="acB"><button id="acGo">이 기체로 출발</button><button id="acBk">뒤로</button></div></div></div></div>
<link rel="stylesheet" href="css/08-tablet.css">
<div id="tab" hidden><div id="tabF"><div id="tabS"><div class="sb"><span id="tabT"></span><span>FlightSim Pad ▮▮▮</span></div><div class="hd"><button data-t="home" id="tabBk">‹</button><span id="tabH"></span><button data-x="1">✕</button></div><div id="tabB"></div><div class="hm"></div></div></div></div>
<link rel="stylesheet" href="css/09-mcdu-tut.css">
<div id="mcT" hidden><div id="mcW"></div></div>
<div id="load" hidden><div id="spin"><i><svg viewBox="0 0 24 24" width="1em" height="1em" fill="currentColor" style="transform:rotate(90deg);vertical-align:-.12em"><path d="M21 16v-2l-8-5V3.5a1.5 1.5 0 00-3 0V9l-8 5v2l8-2.5V19l-2 1.5V22l3.5-1 3.5 1v-1.5L13 19v-5.5z"/></svg></i></div><p id="loadTip"></p></div>
<div id="stl"><div><div id="stb"></div><button id="stx" style="width:100%;margin-top:10px;justify-content:center">확인</button></div></div>
<div id="hp"><div><b style="font-size:15px">조작 안내</b><br>
<details open><summary>비행 조작</summary><p><b>이륙</b> B로 브레이크 해제 → R(또는 슬라이더)로 스로틀 → 약 145kt에서 S(↓)로 기수 올리기 → 상승 후 G로 기어 올리기</p><p><b>착륙</b> 상단 화살표로 활주로 정렬, 청록색 링을 따라 완만히 하강, 기어(G)·플랩(V) 내리고 100~140kt, 하강률 낮게 접지 → B 브레이크</p><p><b>조종</b> S/↓ 기수 올림 · W/↑ 내림 · A/D 롤 · Q/E 방향타 · R/F 또는 Shift/Ctrl 스로틀 · 화면 드래그 = 조종간 (시점 3에서는 자이로로 기체 조종, 드래그로 시점 회전)</p><p><b>장치</b> G 기어 · V 플랩 · B 브레이크 · T 안정화 보조 · P 오토파일럿 · C 시점 · Space 슬로모션 · M 소리 · H 도움말</p><p><b>지상 조향</b> 지상에서 A/D(좌우)는 롤 대신 노즈휠로 방향 전환 (속도가 낮을수록 민첩)</p></details><details><summary>임무 · 비용 · 연료</summary><p><b>비용</b> 착륙료 · 게이트료(도착 게이트) · 서비스료(푸시백·승객 지상조업·케이터링·수하물)가 정산서에 따로 표시 · 케이터링 기본료 $140(대형 $300)+승객 1명당 $9 · 수하물 기본료 $90(대형 $220)+승객 1명당 $5 · 도시 가까운 대형 공항은 운임·연료·착륙료가 높고 소형 공항은 낮음 · 연료비는 공항별 $/kg · 운임은 출발/도착 공항 등급 평균 적용 · 도착 하차 시 운임 수입 (자유 비행은 무과금)<br>· 좌측 패널 「공항 · 연료 시세」에서 거리·방향·$/kg 비교</p><p><b>임무</b> 청록 기둥 승강장에서 멈추면 승객 탑승 → 목적지 공항에 착륙·정지하면 하차 · 연료 시스템 ON이면 주황 기둥 연료 구역에서 충전</p><p><b>엔진·연료</b> K 엔진 시동/정지 · J 연료 시스템 ON/OFF (OFF면 연료 무한)<br>· <b>연료 보급</b> 상단 「연료」 버튼 → 충전 한도 설정 · 게이트에서 연료차 호출(연료비+서비스비) · 연료 구역(주황 기둥)은 자동 정렬 후 날개 아래 충전기 연결</p></details><details><summary>시점 · 화면</summary><p><b>시점·줌</b> 휠/핀치/＋－/(+ -) 확대·축소 · 조종석 시점에서 우클릭 드래그 또는 두 손가락 드래그 = 둘러보기 · 우상단 PC 버튼 = PC/모바일 레이아웃 전환</p></details><details><summary>비상 · 고장</summary><p><b>비상</b> 화재 시 1/2 핸들 당기기 → 3/4 소화제. 마지막 수단 X 두 번 = 비상탈출</p><p><b>고장 실험</b> 5/6 엔진 폭발 · 7/8 엔진 화재 · 9 꼬리 · 0/\ 날개 · ' 동체 폭발 (우측 패널 도식 탭으로도 가능)</p></details><button id="hpMc" style="width:100%;margin-top:8px">MCDU 사용법 익히기</button><button id="hpx" style="width:100%;margin-top:8px">닫기</button></div></div>





<!-- ===================== AI ATC (TURN 1): 기본 구조 · 관제 상태 머신 · ATC 패널 =====================
 독립 모듈. 기존 코드는 읽기만 하고(st, P, RW, RWA, ARW, GS, ACT, ACL, ACI, CFG, rwAt, terrain, att, inMenu),
 항공기를 조작하지 않는다. 관제 허가 ≠ 항공기 조작: 허가가 나도 스로틀/이동/착륙은 조종사가 직접 한다.
 텍스트 자동완성·음성 교신(TURN 3), 택싱 경로(TURN 2), 자동 선행 관제(TURN 4)는 아직 없다. -->
<link rel="stylesheet" href="css/10-atc-core.css">
<div id="atcP" class="off"><div class="ah" id="atcH"><span class="dot" id="atcDot"></span><span id="atcHi"></span><b>ATC</b><span class="sum" id="atcSum">OFF</span><button id="atcOn" title="ATC 켜기/끄기">OFF</button></div>
<div class="ab"><div class="gr"><span>관제소</span><span id="atcSt">—</span><span>주파수</span><span id="atcFq">—</span><span>호출 부호</span><span id="atcCs">—</span><span>관제 상태</span><span id="atcPh">—</span><span>허가</span><span id="atcCl">—</span><span>연결</span><span id="atcCn">—</span></div>
<div class="lg" id="atcLg"></div><div class="rq" id="atcRq"></div><div class="nt" id="atcNt"></div></div></div>


<!-- ===================== AI ATC (TURN 2): Taxiway Network · TaxiwayRouter · TaxiwayRenderer · 진행 안내 =====================
 ALPHA 공항 유도로 데이터는 기존 공항 생성 코드(RW.forEach … if(rw.id=='ALPHA'){…})에 실제로 그려지는 포장면/유도선 좌표에서 그대로 뽑았다.
 - 좌표: 계류장 중심 Cx = rw.x + rw.ts*600, 월드 x = Cx + d, 월드 z = rw.z + z (기존 W(d)/Z(z)와 동일)
 - 남북 유도로: d=±490(전 구간 ±2050), d=±300(|z| 560~1760), d=±150(±1760, 계류장 통과)
 - 동서 유도로: z=-1650,-1000,-575,575,1000,1650 (d -490~490)
 - 활주로 연결로: z=±350,±1000,±1650, d ±490 → 정지선 d=±545(기존 hold()) → 활주로 중심
 - 게이트: GS(i==0)의 정지선 → 58m 직선 → 반경 40m 곡선 → d=±150 유도로 (기존 mkGate 리본과 동일)
 유도로 이름(A,B,…/R1…)은 기존 코드에 이름 표기가 없어 이 모듈이 부여한 것이다. 항공기를 움직이지 않는다. -->
<link rel="stylesheet" href="css/11-atc-taxi.css">


<!-- ===================== AI ATC (TURN 3): ATCComm · 텍스트/음성 교신 · 자동완성 · 한국어 번역 =====================
 음성 출력은 기존 say()를 그대로 사용한다 (선택 인자로 관제소별 음성만 전달). 외부 AI API 없이 로컬 템플릿/규칙으로 동작. -->
<link rel="stylesheet" href="css/12-atc-comm.css">


<!-- ===================== AI ATC (TURN 4): 혼합 관제 (자동 선행 교신 + 요청 기반) · 이관 · 안전 검사 · 통합 =====================
 관제사가 먼저 말하는 자동 교신과 조종사 요청을 함께 처리한다. 허가는 여전히 복창 후에만 유효하며, 항공기를 조작하지 않는다.
 (예외: 푸시백 허가 후 조종사가 패널의 'Start pushback'을 누르면 기존 pbReq()를 호출 — 조종사의 직접 조작) -->


<link rel="stylesheet" href="css/13-wx-path.css">
<div id="fpInfo" aria-live="off"></div>

<!-- ===== 확장 모듈 (Turn 6) ===== -->

<link rel="stylesheet" href="css/20-pad-os.css">
<link rel="stylesheet" href="css/30-mcdu.css">
"""#
