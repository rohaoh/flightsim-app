// css/*.css 원문 (index.html 의 <link> 순서). 레이아웃 엔진이 스타일시트로 파싱한다.
import Foundation

let INDEX_CSS: [(name: String, id: String, text: String)] = [
    (name: "css/00-base.css", id: "", text: #"""
:root{--pn:rgba(8,15,22,.9);--ln:rgba(150,200,230,.28);--tx:#d8ecf7;--gn:#3ddc84;--am:#ffb020;--rd:#ff4538;--mg:#ff6bd6;
--sa:env(safe-area-inset-top,0px);--sb:env(safe-area-inset-bottom,0px);--sl:env(safe-area-inset-left,0px);--sr:env(safe-area-inset-right,0px)}
*{box-sizing:border-box;user-select:none;-webkit-user-select:none;-webkit-tap-highlight-color:transparent}
html,body{margin:0;height:100%;overflow:hidden;background:#0a1117;color:var(--tx);font:12px/1.35 system-ui,"Noto Sans KR",sans-serif;touch-action:none}
#v{position:fixed;inset:0}
.pn{position:fixed;display:flex;flex-direction:column;gap:5px;max-height:62vh;overflow:auto;top:calc(var(--sa) + 34px);z-index:3;touch-action:pan-y}
#L{left:calc(var(--sl) + 6px)}#Rt{right:calc(var(--sr) + 6px);align-items:flex-end}
details{background:var(--pn);border:1px solid var(--ln);border-radius:6px;padding:4px 6px}
summary{font-weight:700;cursor:pointer}
.g{display:flex;flex-wrap:wrap;gap:4px;margin-top:5px;max-width:200px}
button{background:#15222d;color:var(--tx);border:1px solid var(--ln);border-radius:5px;padding:6px 8px;font:inherit;cursor:pointer}
button.on{background:#14532d;border-color:var(--gn)}button.bad{background:#5a1812;border-color:var(--rd)}button.used{opacity:.4}
#tb{position:fixed;top:calc(var(--sa) + 4px);right:calc(var(--sr) + 6px);display:flex;gap:4px;z-index:5;max-width:calc(100vw - 12px);overflow-x:auto;touch-action:pan-x;scrollbar-width:none}#tb button{flex:none;white-space:nowrap}
#tb button{padding:4px 9px}
#gyroBtn{min-width:76px}#gyroBtn.on{background:#14532d;border-color:var(--gn)}
#thr{bottom:calc(var(--sb) + 250px)}
#cockpit{position:fixed;width:min(820px,calc(100vw - 24px));left:50%;right:auto;transform:translateX(-50%);bottom:calc(var(--sb) + 8px);z-index:6;background:linear-gradient(145deg,rgba(9,18,27,.97),rgba(14,29,41,.96));border:1px solid rgba(117,177,207,.42);border-radius:13px;box-shadow:0 12px 38px #0009,inset 0 1px #ffffff14;overflow:hidden}
#cockpitHead{height:34px;padding:5px 10px;display:flex;align-items:center;justify-content:space-between;background:linear-gradient(90deg,#142b3c,#0b1722);border-bottom:1px solid #4c718655;font-weight:800;letter-spacing:.12em}
#cockpitHead small{font-size:9px;color:#82a9bd;margin-left:8px;letter-spacing:.18em}
#foldPfd{padding:3px 12px;border-radius:6px}
#cockpitBody{display:grid;grid-template-columns:minmax(0,1fr) 270px;align-items:center;gap:7px;padding:5px}
#pfd{display:block;width:100%;height:auto;max-height:148px;aspect-ratio:440/210;object-fit:contain;border:1px solid #38566b;border-radius:7px;opacity:1;pointer-events:none;background:#03080d}
#apDeck{display:flex;flex-wrap:wrap;align-content:center;gap:4px;padding:2px}
.apTitle{width:100%;font-size:11px;letter-spacing:.15em;color:#9fc3d7}
.apTitle b{float:right;color:#f6bd55;letter-spacing:.08em}
#apToggle{width:100%;font-weight:800;letter-spacing:.12em;background:linear-gradient(#14543f,#0d352a);border-color:#39b981}
#apToggle.on{background:linear-gradient(#8a2720,#4b1714);border-color:#ff756b}
.apGroup{display:flex;align-items:center;gap:4px;width:100%;padding:4px 0;border-top:1px solid #ffffff14}
.apGroup label{flex:1;min-width:78px;font-size:9px;color:#86a8bb;letter-spacing:.1em}
.apGroup label b{display:block;color:#e4f4ff;font-size:13px;margin-top:2px}
.apGroup button{padding:5px 7px;font-size:10px}
#cockpit.folded #cockpitBody{display:none}
#cockpit.folded{width:min(270px,calc(100vw - 24px));left:auto;right:12px;transform:none}
#cockpit.folded #cockpitHead{border:0}
body.mob #cockpit{left:50%;right:auto;bottom:calc(var(--sb) + 5px);width:calc(100vw - 12px);transform:translateX(-50%)}
body.mob #cockpitBody{grid-template-columns:minmax(0,1fr);gap:3px;padding:4px}
body.mob #pfd{max-height:104px;width:100%}
body.mob #apDeck{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:3px;padding:1px}
body.mob .apTitle,body.mob #apToggle{grid-column:1/-1}
body.mob .apGroup{display:flex;flex-wrap:wrap;justify-content:center}
body.mob .apGroup label{width:100%;text-align:center}
body.mob .apGroup button{flex:1}
body.mob #L,body.mob #Rt{max-width:34vw}
body.mob .pn{max-height:42vh;top:calc(var(--sa) + 36px)}
body.mob #thr{bottom:calc(var(--sb) + 175px)}
body.mob .apGroup{padding:2px 0}
body.mob .apGroup button{padding:3px 5px;font-size:9px}
body.mob .apGroup label b{font-size:11px}
body.mob #cockpit.folded{width:min(270px,calc(100vw - 24px));left:auto;right:12px;transform:none}body.mob #cockpit.folded #cockpitBody{display:none}
body.mob #tb button{padding:3px 6px;font-size:11px}
#al{position:fixed;top:calc(var(--sa) + 6px);left:50%;transform:translateX(-50%);font-weight:800;font-size:15px;color:var(--rd);white-space:nowrap;pointer-events:none;animation:bl .7s infinite;z-index:4;text-shadow:0 0 6px #000}
@keyframes bl{50%{opacity:.25}}
#tt{position:fixed;top:calc(var(--sa) + 30px);left:50%;transform:translateX(-50%);background:var(--pn);border:1px solid var(--ln);padding:5px 12px;border-radius:6px;display:none;max-width:56vw;text-align:center;z-index:4;pointer-events:none}
#nav{position:fixed;top:calc(var(--sa) + 66px);left:50%;transform:translateX(-50%);z-index:3;background:var(--pn);border:1px solid var(--ln);border-radius:16px;padding:2px 4px 2px 10px;display:flex;gap:7px;align-items:center;white-space:nowrap}
#nav svg{width:20px;height:20px;color:var(--gn)}
#nav button{padding:2px 7px;border-radius:10px}
#msg,#hp{position:fixed;inset:0;display:none;align-items:center;justify-content:center;background:rgba(0,0,0,.62);z-index:9}
#msg>div,#hp>div{background:#0f1a24;border:1px solid var(--ln);border-radius:10px;padding:16px 20px;text-align:center;max-width:88vw;max-height:90vh;overflow:auto}
#hp>div{text-align:left;line-height:1.6;touch-action:pan-y}
#msg h2{margin:0 0 6px;font-size:20px}#msg p{margin:0 0 8px}
#ms{display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin:8px 0 12px}
#ms div{background:#070d13;border:1px solid var(--ln);border-radius:6px;padding:5px 4px;font-size:11px}
#ms b{display:block;font-size:14px;color:#8fd3ff;margin-top:2px}
#thr{position:fixed;right:calc(var(--sr) + 8px);bottom:calc(var(--sb) + 8px);background:var(--pn);border:1px solid var(--ln);border-radius:6px;padding:6px 8px;width:112px;z-index:3}
#thr{width:auto;padding:6px;background:linear-gradient(#2a2f35,#171b20);touch-action:none;user-select:none}
#thr .pd{display:flex;gap:8px}#thr .pc{display:flex;flex-direction:column;align-items:center}
#thr .pt{font:700 9px sans-serif;letter-spacing:.5px;color:#9db2c0;margin-bottom:4px}#thr .pt b{color:var(--gn)}
#thr .pq{position:relative;height:130px;width:104px;background:#0c0f12;border-radius:4px;box-shadow:inset 0 2px 6px #000}
#thr #fq{width:56px}#thr #gq{width:86px}
#thr .sl{position:absolute;top:10px;bottom:10px;width:6px;background:#000;border-radius:3px;box-shadow:inset 0 0 3px #555}
#thr .sc i{position:absolute;left:0;right:0;font:normal 8px sans-serif;color:#8fa;text-align:center;transform:translateY(-50%);pointer-events:none;opacity:.8}
#thr .sc{position:absolute;top:10px;bottom:10px;left:0;right:0}#thr .sc:not(.fs) i{left:auto;right:2px;width:40px;text-align:right;font-size:8px;color:#ffb020}
#thr .pq:not(#fq) .sc i{pointer-events:auto;cursor:pointer;padding:4px 3px;background:#0006;border-radius:3px}
#thr .sc i::before{content:"";position:absolute;top:50%;left:-4px;width:4px}
#thr .fs i{left:auto;right:2px;width:30px;text-align:right;color:#ffb020}
#thr .lv{position:absolute;width:22px;height:30px;margin-top:-5px;border-radius:4px;cursor:grab;background:linear-gradient(90deg,#444,#bbb 45%,#555);box-shadow:0 3px 5px #000b,inset 0 1px #fff8;touch-action:none}
#thr .lv:active{cursor:grabbing}#thr .lv::after{content:"";position:absolute;left:3px;right:3px;top:13px;height:3px;background:#111;border-radius:2px}
#thr #tbar{position:absolute;width:52px;height:10px;margin-top:5px;border-radius:3px;cursor:grab;background:linear-gradient(#999,#444);box-shadow:0 2px 4px #000b,inset 0 1px #fff6;touch-action:none}#thr .tl{background:linear-gradient(90deg,#222,#666 45%,#222)}#thr #t1{}
#thr .fl{background:linear-gradient(90deg,#664,#dd9 45%,#774)}
#thr .gl{height:40px;width:20px;background:linear-gradient(90deg,#555,#ddd 45%,#666)}
#thr .gl::after{display:none}#thr .gl span{position:absolute;left:-6px;bottom:-14px;width:32px;height:32px;border-radius:50%;background:radial-gradient(circle at 50% 50%,#222 0 28%,#777 30% 40%,#222 42%);border:3px solid #333;box-shadow:0 3px 5px #000b,inset 0 0 0 2px #999;transition:none}
#thr .gs{position:absolute;right:5px;top:10px;font:8px sans-serif;color:#9db2c0}
#thr .gs div{display:flex;align-items:center;gap:3px;margin-bottom:12px}
#thr .gs u{display:block;width:10px;height:10px;border-radius:50%;background:#222;box-shadow:inset 0 0 2px #000}
#thr .gs u.lg{background:#3ddc84;box-shadow:0 0 6px #3ddc84}#thr .gs u.lr{background:#ff4538;box-shadow:0 0 6px #ff4538}
#cp{position:fixed;inset:0;pointer-events:none;display:none;box-shadow:inset 0 0 150px rgba(0,0,0,.55);background:linear-gradient(180deg,rgba(255,255,255,.05),transparent 22%,transparent 72%,rgba(0,0,0,.2));z-index:1}
#sm{position:fixed;inset:0;pointer-events:none;display:none;box-shadow:inset 0 0 90px rgba(56,189,248,.4);z-index:1}
.h{font-size:11px;color:#9bb8c9;max-width:200px;margin-top:4px}
#sch{width:112px;height:104px;display:block}
#sch [data-p]{cursor:pointer;stroke-width:1.5}
/* 글래스 콕핏 테마 */
:root{--pn:linear-gradient(180deg,rgba(38,43,49,.93),rgba(17,20,24,.95));--ln:#59626c;--tx:#e8edf0}
body{font-family:"B612","Roboto Condensed",system-ui,"Noto Sans KR",sans-serif}
button{background:linear-gradient(#3b424a,#23282e);border-color:#0b0d0f;box-shadow:inset 0 1px #ffffff2a,0 2px 3px #0008;border-radius:3px}
button:active{transform:translateY(1px)}button.on{background:#1d2a22;box-shadow:inset 0 -3px #3ddc84}
details,#thr,#nav,#tt{border-radius:4px;box-shadow:inset 0 1px #ffffff1c,0 6px 18px #0007}
summary,.apTitle{color:#7fe3ff;letter-spacing:.08em}
#cockpit{background:linear-gradient(#3a4047,#1a1e23);border:2px solid #0b0d0f;border-radius:10px}
#cockpitHead{background:#24292f}#pfd{border:5px solid #08090a}
#ck div{white-space:nowrap}
/* 배치 편집 / 진짜 HUD */
.cu{left:var(--cx)!important;top:var(--cy)!important;right:auto!important;bottom:auto!important;transform:scale(var(--cs,1))!important;transform-origin:0 0}
.hid{display:none!important}
.editing .ed{outline:2px dashed #ffd400;outline-offset:2px;cursor:move;touch-action:none!important}
.editing .ed *{pointer-events:none}
.rsz{position:fixed;width:28px;height:28px;border-radius:50%;background:#ffd400;color:#000;display:none;z-index:60;text-align:center;line-height:28px;font-weight:800;touch-action:none;box-shadow:0 2px 6px #000a}
.editing .rsz{display:block}
#eb{position:fixed;left:50%;top:calc(var(--sa) + 100px);transform:translateX(-50%);z-index:70;display:none;background:rgba(10,14,18,.94);border:1px solid #ffd400;border-radius:8px;padding:8px 10px;max-width:94vw;text-align:center}
.editing #eb{display:block}
#eb label{margin:0 6px;white-space:nowrap}#eb input[type=range]{width:90px;vertical-align:middle}
#hudc{position:fixed;inset:0;width:100%;height:100%;pointer-events:none;display:none;z-index:2}
body.hudmode #hudc{display:block}
body.hudmode #cockpit,body.hudmode #L,body.hudmode #Rt,body.hudmode #thr,body.hudmode #nav,body.hudmode #cp{display:none!important}
#bigR{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:4px;padding:5px 6px 0}
#bigR div{background:#04080c;border:1px solid #38566b;border-radius:5px;padding:2px 4px 3px;text-align:center;line-height:1.05}
#bigR small{display:block;font-size:10px;letter-spacing:.14em;color:#7fa8bf}
#bigR b{font-size:32px;font-weight:800;color:#3ddc84;font-variant-numeric:tabular-nums;font-family:system-ui,sans-serif}
#bigR i{font-style:normal;font-size:10px;color:#7fa8bf;margin-left:2px}
body.mob #bigR{gap:3px;padding:3px 4px 0}body.mob #bigR b{font-size:23px}body.mob #bigR small{font-size:8px}
#cockpit.folded #bigR{grid-template-columns:1fr 1fr}#cockpit.folded #bigR div:nth-child(n+3){display:none}#cockpit.folded #bigR b{font-size:24px}
#mi{position:fixed;top:calc(var(--sa) + 98px);left:50%;transform:translateX(-50%);z-index:3;background:var(--pn);border:1px solid var(--ln);border-radius:5px;padding:4px 10px;text-align:center;max-width:min(340px,46vw);font-size:11px;pointer-events:none;box-shadow:0 6px 18px #0007}
#mi small{display:block;color:#9bb8c9;font-size:10px}#miBd{pointer-events:auto;margin-top:4px;padding:6px 14px;font-weight:800;font-size:12px;background:#1f6f4a;border:1px solid #3ddc84;color:#fff;border-radius:6px;cursor:pointer;touch-action:manipulation}#mi b{color:#7fe3ff}
.bar{height:5px;background:#0a1117;border-radius:3px;margin-top:3px;overflow:hidden}.bar i{display:block;height:100%;background:#22d3ee}
body.cmk #cockpit,body.cmk #nav,body.cmk #mi{display:none!important}
body.mob #mi{max-width:32vw;font-size:10px;padding:3px 6px}body.hudmode #mi{display:none}
#menu{position:fixed;inset:0;z-index:9999;display:flex;flex-direction:column;align-items:center;justify-content:safe center;gap:20px;overflow:auto;padding:16px;background:rgba(5,15,30,.35);backdrop-filter:blur(7px);color:#fff}
#menu[hidden],#menu [hidden]{display:none!important}
#logo{text-align:center;max-width:100%}
#menu h1{margin:0;padding:0 .15em;font:italic 900 clamp(48px,14vw,112px)/1.05 "Avenir Next","Segoe UI",system-ui,sans-serif;letter-spacing:-.04em;background:linear-gradient(180deg,#fff 45%,#bfe3ff);-webkit-background-clip:text;background-clip:text;color:transparent;filter:drop-shadow(0 6px 14px #001a33aa)}
#menu h1 span{background:linear-gradient(100deg,#38bdf8,#818cf8 35%,#fbbf24 65%,#38bdf8) 0/250% 100%;-webkit-background-clip:text;background-clip:text;color:transparent;padding-right:.08em;animation:shine 5s linear infinite}
#trail{position:relative;height:3px;margin:6px 24px;background:linear-gradient(90deg,transparent,#7dd3fc,#fff)}
#trail i{position:absolute;right:-20px;top:-13px;font:normal 24px/28px system-ui}
#logo p{margin:12px 0 0;font-size:12px;letter-spacing:.4em;opacity:.85}
@keyframes shine{to{background-position:-250% 0}}
#menu [data-pg]{display:flex;flex-direction:column;gap:12px;width:min(320px,100%)}
#menu button,#menu select{font-size:18px;padding:12px;border-radius:10px;border:1px solid #fff6;background:#0b1f33dd;color:#fff}
#menu [data-pg="home"] button{position:relative;overflow:hidden;padding-bottom:20px;padding-top:14px}
#menu .fly{position:absolute;left:0;bottom:7px;width:100%;height:3px;pointer-events:none;background:linear-gradient(90deg,transparent,#7dd3fc,#fff)}
#menu .fly i{position:absolute;right:0;top:-9px;font:normal 18px/20px system-ui}
#menu label{display:flex;flex-direction:column;gap:4px}
#load{position:fixed;inset:0;z-index:10000;display:flex;flex-direction:column;align-items:center;justify-content:center;background:#000;color:#fff;visibility:visible!important}
#load[hidden]{display:none}
#spin{position:relative;width:96px;height:96px;animation:spin 1.3s linear infinite}
#spin::before{content:"";position:absolute;inset:0;border-radius:50%;background:conic-gradient(transparent 20deg,#fff);-webkit-mask:radial-gradient(closest-side,transparent calc(100% - 4px),#000 calc(100% - 3px));mask:radial-gradient(closest-side,transparent calc(100% - 4px),#000 calc(100% - 3px))}
#spin i{position:absolute;left:50%;top:-12px;margin-left:-14px;width:28px;text-align:center;font:normal 26px/28px system-ui}
#loadTip{position:absolute;bottom:12%;left:20px;right:20px;margin:0;text-align:center;font-size:15px}
@keyframes spin{to{transform:rotate(360deg)}}
body.inmenu>*:not(#menu):not(#load){visibility:hidden!important}body.inmenu .gl{visibility:visible!important}

/* ===== 버튼 UI 개선 (흰색 아이콘) ===== */
button{--r:9px;display:inline-flex;align-items:center;justify-content:flex-start;gap:7px;min-height:34px;padding:6px 10px;text-align:left;line-height:1.15;font-weight:600;font-size:12px;letter-spacing:.01em;color:#fff;border:1px solid #0b0d0f;border-radius:var(--r);background:linear-gradient(180deg,#4a5561,#2b333b);box-shadow:inset 0 1px #ffffff38,inset 0 -2px #0004,0 3px 6px #0007;transition:filter .12s,transform .08s}
button:hover{filter:brightness(1.15)}button:active{transform:translateY(1px) scale(.97);filter:brightness(.9)}
button[data-ic]::before{content:"";flex:none;width:1.35em;height:1.35em;background:#fff;-webkit-mask:var(--m) center/contain no-repeat;mask:var(--m) center/contain no-repeat;filter:drop-shadow(0 1px 1px #0008)}
button.on{background:linear-gradient(180deg,#1f7a50,#134a33);border-color:#3ddc84;box-shadow:inset 0 1px #ffffff40,0 0 0 1px #3ddc8466,0 0 12px #3ddc8455}
.g button.on::after{content:"";margin-left:auto;flex:none;width:8px;height:8px;border-radius:50%;background:#5dffa5;box-shadow:0 0 8px #3ddc84}
button.bad{background:linear-gradient(180deg,#b3342a,#6b1a14);border-color:#ff756b;box-shadow:inset 0 1px #ffffff40,0 0 12px #ff3b2f66}
button.used{opacity:.4;filter:grayscale(.6)}
.g{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:6px;min-width:208px;max-width:236px;margin-top:6px}
.g>svg{grid-column:1/-1;justify-self:center}#ck{display:block}
details{padding:6px 7px;border-radius:10px}
summary{display:flex;align-items:center;gap:6px;list-style:none;font-size:12px;font-weight:800;padding:2px 2px}
summary::-webkit-details-marker{display:none}
summary::after{content:"";margin-left:auto;width:6px;height:6px;border:solid #9fb4c2;border-width:0 2px 2px 0;transform:rotate(45deg);transition:transform .2s}
details[open]>summary::after{transform:rotate(-135deg)}
#tb{gap:6px;padding:2px}
#tb button{min-width:36px;height:36px;padding:0 11px;justify-content:center;border-radius:11px;background:linear-gradient(180deg,#3f4a56dd,#222a31ee);border-color:#ffffff30}
#tb button.ico{font-size:0;padding:0;gap:0;width:36px}
#tb button.ico::before{width:20px;height:20px}
#tbm.mt{background:linear-gradient(180deg,#8a2720,#4b1714)}
#gyroBtn{min-width:0}
#apToggle{min-height:40px;justify-content:center;font-size:13px;border-radius:10px}
.apGroup button{flex:1;justify-content:center;min-height:34px;font-size:12px;padding:5px 6px}
#foldPfd{min-height:26px;padding:3px 12px}
#nav button{min-height:26px;padding:2px 10px;border-radius:13px}
#menu button{display:flex;justify-content:center}
body.mob button{min-height:32px;padding:5px 7px;font-size:11px;gap:5px}
body.mob .g{grid-template-columns:1fr;min-width:0;max-width:none;gap:5px}
body.mob #tb button{height:34px;min-width:34px;padding:0 8px;font-size:11px}
body.mob #tb button.ico{width:34px;padding:0;font-size:0}
body.mob .apGroup button{min-height:30px;font-size:11px;padding:3px 4px}
body.mob #apToggle{min-height:34px}
.apGroup button[data-ap]{display:none}
.dial{position:relative;flex:none;width:68px;height:68px;touch-action:none;cursor:grab;user-select:none;-webkit-user-select:none}
.dial:active{cursor:grabbing}.dial svg{width:100%;height:100%;display:block;filter:drop-shadow(0 3px 4px #000a)}
.dial i{position:absolute;top:50%;margin-top:-9px;font:800 13px/18px system-ui;color:#9fc3d7;pointer-events:none;font-style:normal}
.dial .dm{left:-1px}.dial .dp{right:-1px}
body.mob .dial{width:54px;height:54px}body.mob .dial i{font-size:11px}
.apGroup:has(.dial){padding:3px 0}
#cockpit{width:min(600px,calc(100vw - 24px));opacity:.9;border-radius:9px}
#cockpitHead{height:26px;padding:3px 8px;font-size:11px}#cockpitHead small{display:none}
#cockpitBody{grid-template-columns:minmax(0,1fr) 190px;gap:5px;padding:4px}
#pfd{max-height:92px;border-width:3px}
#bigR{gap:3px;padding:3px 4px 0}#bigR b{font-size:20px}#bigR small{font-size:8px}#bigR i{font-size:8px}
.dial{width:46px;height:46px}.dial i{font-size:11px}
.apTitle{font-size:9px}#apToggle{min-height:28px;font-size:11px}
.apGroup label{min-width:60px;font-size:8px}.apGroup label b{font-size:11px}
body.mob #cockpit{width:calc(100vw - 12px);opacity:.88}
body.mob #pfd{max-height:58px}body.mob #bigR b{font-size:16px}body.mob #bigR small{font-size:7px}
body.mob .dial{width:40px;height:40px}body.mob .dial i{display:none}
body.mob #apToggle{min-height:26px}body.mob .apTitle{display:none}
#thr,body.mob #thr{bottom:calc(var(--sb) + 8px)}
#cockpit{left:calc(var(--sl) + 6px);bottom:calc(var(--sb) + 6px);transform:none;width:min(300px,46vw);opacity:.92}
body.mob #cockpit{left:calc(var(--sl) + 6px);bottom:calc(var(--sb) + 4px);transform:none;width:min(270px,46vw)}
#cockpitBody,body.mob #cockpitBody{grid-template-columns:minmax(0,1fr);gap:4px;padding:4px}
#pfd{max-height:130px;width:100%;aspect-ratio:440/210}body.mob #pfd{max-height:96px}
#bigR b{font-size:17px}body.mob #bigR b{font-size:14px}
#apDeck,body.mob #apDeck{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:4px;padding:0}
#apDeck .apTitle,#apToggle{grid-column:1/-1}
.apGroup,body.mob .apGroup{flex-direction:column;justify-content:center;gap:2px;padding:3px 0}
.apGroup label,body.mob .apGroup label{width:100%;min-width:0;text-align:center}
.apGroup .dial{margin:0 auto}
#apRoute{min-height:22px;padding:2px 8px;font-size:10px;justify-content:center}
.dial{width:44px;height:44px}body.mob .dial{width:38px;height:38px}
.hb{display:flex;gap:5px}#pfdOnly{min-height:26px;padding:3px 10px;border-radius:6px}
#cockpit.po #bigR,#cockpit.po #apDeck{display:none}
#cockpit.po #cockpitHead>span:first-child{display:none}
#cockpit.po #cockpitHead{justify-content:flex-end;height:28px}
#cockpit.po #cockpitBody{padding:0 4px 4px}
"""#),
    (name: "css/01-ui-v2.css", id: "uiv2", text: #"""
:root{--pn:rgba(10,18,28,.78);--ln:rgba(140,190,225,.22);--tx:#e4f1fa;--gn:#34d399;--am:#fbbf24;--rd:#f87171;--ac:#38bdf8}
button{background:linear-gradient(#1a2b3a,#122030);border:1px solid var(--ln);border-radius:8px;transition:transform .12s,background .15s,border-color .15s,box-shadow .15s;letter-spacing:.01em}
button:hover{border-color:var(--ac);box-shadow:0 0 0 1px #38bdf855,0 4px 14px #0006}
button:active{transform:translateY(1px) scale(.98)}
button.on{background:linear-gradient(#17694a,#0f4a35);border-color:var(--gn)}
details,.pn>details{background:var(--pn);border:1px solid var(--ln);border-radius:12px;box-shadow:0 8px 24px #0008,inset 0 1px #ffffff12}
summary{font-weight:700;letter-spacing:.04em}
#tb{padding:4px;background:rgba(8,14,22,.72);border:1px solid var(--ln);border-radius:12px}
#tb button{border-radius:8px;font-weight:600}
#tbmo{color:#fde68a;border-color:#a16207;background:linear-gradient(#3a2a08,#2a1d05);font-variant-numeric:tabular-nums}
#cockpit{border-radius:16px;border-color:rgba(56,189,248,.35)}
#cockpitHead{background:linear-gradient(90deg,#10303f,#0a1520);color:#bfe9ff}
#bigR b{font-variant-numeric:tabular-nums;text-shadow:0 0 12px currentColor}
#menu button,#msg button{border-radius:10px;padding:10px 14px;font-weight:700}
#menu select{border-radius:8px;background:#0f1b27;color:var(--tx);border:1px solid var(--ln);padding:7px}
#msg>div{border-radius:16px;box-shadow:0 20px 60px #000a}
#tt{border-radius:10px;}
"""#),
    (name: "css/02-hud.css", id: "", text: #"""
#tp{position:fixed;left:calc(var(--sl) + 8px);top:calc(var(--sa) + 8px);z-index:6;padding:4px 10px;border-radius:99px;background:rgba(8,14,22,.82);border:1px solid var(--ln);color:#bfe9ff;font-size:11px;display:none;pointer-events:none}#boot{position:fixed;inset:0;z-index:99;background:#0a1117;color:#bfe9ff;display:flex;align-items:center;justify-content:center;font:600 14px system-ui,sans-serif;letter-spacing:.1em}#hp p{margin:5px 0;line-height:1.55}#hp details{margin:6px 0}#hp summary{padding:4px}#stl{position:fixed;inset:0;display:none;align-items:center;justify-content:center;background:rgba(0,0,0,.55);z-index:10}#stl>div{background:#0f1a24;border:1px solid var(--ln);border-radius:14px;padding:16px 20px;width:min(340px,90vw)}#stb h3{margin:0 0 10px;font-size:15px}#stb .r{display:flex;justify-content:space-between;padding:5px 0;border-bottom:1px solid #ffffff14;font-size:13px}#stb .t{font-size:15px;border-bottom:2px solid #ffffff40}#stb .p{color:#34d399}#stb .m{color:#f87171}#stb .w{margin-top:8px;color:#fbbf24;font-weight:700}#acp{position:fixed;inset:0;z-index:5;background:rgba(5,12,22,.94);display:flex;gap:14px;padding:calc(var(--sa) + 14px) 14px calc(var(--sb) + 14px);overflow:auto;color:#fff;align-items:stretch;text-align:left}
#acp[hidden]{display:none!important}
#acL{flex:0 0 230px;display:flex;flex-direction:column;gap:8px;overflow:auto}
#menu #acL button{font-size:14px;flex-direction:column;align-items:flex-start;justify-content:center;gap:2px;padding:10px 12px;text-align:left}
#acL button small{opacity:.75;font-size:11px;font-weight:500}
#acL .sw{display:inline-block;width:10px;height:10px;border-radius:50%;margin-right:6px;vertical-align:-1px}
#acR{flex:1;min-width:0;display:flex;flex-direction:column;gap:10px;overflow:auto}
#acV{background:#0b1a2a;border:1px solid var(--ln);border-radius:12px;padding:8px;text-align:center}
#acC{width:100%;height:min(42vh,320px);display:block;border-radius:8px;touch-action:none;cursor:grab}#acV small{display:block;margin-top:4px;color:#7fa8bf;font-size:11px}
#acI{display:grid;grid-template-columns:1fr 1fr;gap:6px}
#acI div{background:#0b1a2a;border:1px solid var(--ln);border-radius:8px;padding:6px 9px;font-size:12px}
#acI b{display:block;font-size:15px;color:#8fd3ff;margin-top:1px}
#acB{display:flex;gap:8px}#acB button{flex:1;font-size:16px!important}
@media(max-width:640px){#acp{flex-direction:column}#acL{flex:none;flex-direction:row;overflow-x:auto}#menu #acL button{min-width:158px;flex:none}#acC{height:32vh}}
"""#),
    (name: "css/03-cockpit.css", id: "", text: #"""
#cockpit{width:min(430px,54vw)}body.mob #cockpit{width:min(380px,58vw)}#pfd,body.mob #pfd{max-height:none;width:100%;height:auto;aspect-ratio:440/210}#cockpit{width:min(680px,64vw)}body.mob #cockpit{width:min(540px,68vw)}#cockpit.po{width:min(900px,82vw)}body.mob #cockpit.po{width:min(760px,86vw)}#pfd,body.mob #pfd{max-height:none;width:100%;height:auto;aspect-ratio:440/210}
"""#),
    (name: "css/04-throttle.css", id: "", text: #"""
#thr .pq{background:linear-gradient(#0e1318,#06090c);border:1px solid #2b3640;border-radius:8px;box-shadow:inset 0 3px 8px #000,0 1px #ffffff12}
#thr .sl{width:8px;margin-left:-1px;background:linear-gradient(90deg,#000,#222a31 50%,#000);box-shadow:inset 0 0 4px #000,0 0 0 1px #313b44}
#thr .lv.tl{width:26px;height:36px;margin-left:-2px;margin-top:-8px;border-radius:7px;background:repeating-linear-gradient(0deg,#0007 0 2px,#0000 2px 6px),linear-gradient(90deg,#2d3238,#cdd3d8 46%,#454b52);box-shadow:0 5px 8px #000c,inset 0 1px #fffb,inset 0 -2px 3px #0008}
#thr .lv.tl::after{left:6px;right:6px;top:4px;height:4px;background:#d23a32;border-radius:2px}
#thr #tbar{height:12px;width:54px;margin-left:-1px;margin-top:4px;border-radius:6px;background:linear-gradient(#c3c9ce,#5a6168);box-shadow:0 3px 5px #000c,inset 0 1px #fffa}
#thr .pq{touch-action:none}
"""#),
    (name: "css/05-easy.css", id: "", text: #"""
body.easy #L,body.easy #Rt,body.easy #cockpit,body.easy #thr,body.easy #ckb,body.easy #cp,body.easy #sm,body.easy #al,body.easy #tt,body.easy #fcp,body.easy #ltq,body.easy #bigR{display:none!important}#tb button.ez.on{background:#1f6f4a;border-color:#3ddc84;color:#fff}
"""#),
    (name: "css/06-ckbar.css", id: "", text: #"""
#ckb{display:none;position:fixed;left:50%;transform:translateX(-50%);bottom:var(--bh,calc(var(--sb) + 8px));width:min(760px,calc(100vw - 16px));z-index:7;grid-auto-flow:column;grid-template-rows:repeat(2,46px);grid-auto-columns:minmax(66px,1fr);gap:5px;overflow-x:auto;touch-action:pan-x;padding:5px;background:rgba(8,15,22,.84);border:1px solid var(--ln);border-radius:12px;scrollbar-width:none}#ckb button{font-weight:700;font-size:13px;padding:0 6px;border-radius:8px;white-space:nowrap}body.vbx #ckb{display:grid}body.hudmode #ckb,body.inmenu #ckb{display:none!important}#ckb button.on{background:#1f6f4a;border-color:#3ddc84}
"""#),
    (name: "css/07-alerts.css", id: "", text: #"""
#al.ack{animation:none!important}#al{top:calc(var(--sa) + 44px)!important;z-index:20!important;font-size:17px;text-shadow:0 0 3px #000,0 0 8px #000,0 0 14px #000}#tt{top:calc(var(--sa) + 74px)!important;z-index:20!important}#nav{top:calc(var(--sa) + 108px)!important}#tb.fold button:not(.keep){display:none}
"""#),
    (name: "css/08-tablet.css", id: "", text: #"""
#tab{position:fixed;inset:0;z-index:9000;display:flex;align-items:center;justify-content:center;background:rgba(0,0,0,.4);padding:12px;touch-action:none}#tab[hidden]{display:none}
#tabF{width:min(600px,100%);height:min(450px,calc(100vh - 24px - var(--sa) - var(--sb)));background:#050607;border-radius:26px;padding:12px;box-shadow:0 0 0 2px #2c3238,0 18px 50px #000c;display:flex}
#tabS{flex:1;min-width:0;border-radius:16px;overflow:hidden;display:flex;flex-direction:column;color:#e8f1f8;background:linear-gradient(160deg,#0f2a44,#16385a 55%,#1b2f66);font-family:system-ui,sans-serif}
#tabS .sb{display:flex;justify-content:space-between;padding:6px 14px;font-size:11px;opacity:.85}
#tabS .hd{display:flex;align-items:center;gap:8px;padding:2px 10px 6px;font-weight:700;font-size:15px}
#tabS .hd span{flex:1}#tab button{min-height:0;padding:4px 10px;border-radius:10px;background:#ffffff1f;border:1px solid #ffffff30;box-shadow:none;color:#fff;font-size:14px;justify-content:center}
#tabB{flex:1;overflow:auto;padding:4px 14px 8px}#tabB:has(.mp){overflow:hidden}#tabB .ap{display:grid;grid-template-columns:repeat(auto-fill,minmax(110px,1fr));gap:12px;padding-top:10px}
#tabB .ap button{flex-direction:column;gap:6px;padding:14px 6px;font-size:13px;border-radius:16px}#tabB .ap i{font:normal 30px/1 system-ui}
#tabB .cd{background:#ffffff14;border:1px solid #ffffff22;border-radius:14px;padding:12px;margin-bottom:8px}#tabB .rt{display:flex;align-items:center;justify-content:space-between;font-size:30px;font-weight:800}
#tabB .rt small{display:block;font-size:11px;font-weight:400;opacity:.7}#tabB .kv{display:grid;grid-template-columns:1fr 1fr;gap:6px 12px;font-size:13px;margin-top:8px}#tabB .kv b{display:block;font-size:15px}
#tabB .bc{height:34px;margin-top:10px;border-radius:4px;background:repeating-linear-gradient(90deg,#fff 0 2px,#0000 2px 4px,#fff 4px 5px,#0000 5px 8px,#fff 8px 11px,#0000 11px 12px)}
#tabS .hm{height:5px;width:90px;border-radius:3px;background:#fff9;margin:6px auto}#tabB .sr{display:flex;align-items:center;gap:6px;margin:5px 0;font-size:13px}#tabB .sr span{width:58px;opacity:.7}#tabB .sr b{flex:1;text-align:center;font-size:14px}#tabB .sr button{width:34px;font-size:16px}#tabB .go{width:100%;margin-top:8px;padding:10px;font-size:15px;font-weight:800;background:#1f6f4a;border-color:#3ddc84}#tabB .go.cx{background:#6f2a1f;border-color:#ff7a5a}#tabB .nt{font-size:11px;opacity:.7;margin-top:6px;line-height:1.4}#tabB .stt{font-size:12px;color:#ffd166;margin-top:6px}
#tabB{animation:tabIn .18s ease-out;overscroll-behavior:contain;touch-action:pan-y}@keyframes tabIn{from{opacity:0;transform:translateY(6px)}}
#tabB .sr button{width:40px;height:34px}#tabB .sw{width:auto;padding:5px 14px;margin:2px auto 6px;display:flex;font-size:13px}
#tabB .pg{height:6px;border-radius:3px;background:#ffffff26;margin-top:8px;overflow:hidden}#tabB .pg i{display:block;height:100%;background:#3ddc84;transition:width .6s}
#tabB .ds{font-size:12px;color:#9fe8c0;margin-top:4px}#tabS .hm{cursor:pointer;height:6px;margin:8px auto 6px}
#tabB .ap button:active,#tabB .go:active{transform:scale(.97)}
@media(max-height:430px){#tabF{border-radius:18px;padding:8px}#tabB .ap{gap:8px;padding-top:4px}#tabB .ap button{padding:8px 6px}#tabB .rt{font-size:22px}#tabS .sb{padding:3px 12px}}
"""#),
    (name: "css/09-mcdu-tut.css", id: "", text: #"""
#mcT{position:fixed;inset:0;z-index:9100;display:flex;align-items:center;justify-content:center;background:rgba(0,0,0,.6);padding:8px;touch-action:none}#mcT[hidden]{display:none}
#mcW{width:min(420px,100%);max-height:96vh;overflow:auto;background:#1b2024;border:2px solid #4a545b;border-radius:14px;color:#fff;touch-action:pan-y}
#mcW .mh{display:flex;justify-content:space-between;align-items:center;padding:10px 10px 6px}
#mcG{position:sticky;top:0;z-index:2;margin:0 10px 8px;background:#0f1a24;border:1px solid #3dc0ff66;border-radius:10px;padding:8px 10px;font-size:13px;line-height:1.5}#mcG small{opacity:.7;display:block}
#mcSc{display:grid;grid-template-columns:28px 1fr 28px;margin:0 10px;background:#020503;border:3px solid #000;border-radius:6px;padding:4px 2px;font:bold 13px/26px monospace}
#mcSc .ti{text-align:center}#mcSc .tx{display:flex;justify-content:space-between;white-space:pre;min-width:0}#mcSc .sp{white-space:pre;grid-column:2}
#mcSc .ls{min-height:0!important;height:18px;width:20px;align-self:center;justify-self:center;padding:0!important;border-radius:3px!important;background:#59636b!important;border:0!important;box-shadow:none!important}
#mcF,#mcK{display:grid;gap:4px;margin:8px 10px 0}#mcK{margin-bottom:10px}#mcF{grid-template-columns:repeat(4,1fr)}#mcK{grid-template-columns:repeat(6,1fr)}
#mcW .mh button,#mcF button,#mcK button,#mcG button{min-height:0;padding:6px 2px;justify-content:center;font-size:12px;border-radius:6px}#mcG button{padding:6px 12px;margin:6px 6px 0 0}
#mcW .hi{outline:3px solid #ffd400;outline-offset:1px;animation:mcp .8s ease-in-out infinite}@keyframes mcp{50%{outline-color:#fff6}}
"""#),
    (name: "css/10-atc-core.css", id: "", text: #"""
.aic{width:14px;height:14px;vertical-align:-3px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;flex:none}
#atcP .ah .aic{width:15px;height:15px;color:#7fe3ff}
#atcP{position:fixed;right:calc(var(--sr,0px) + 8px);top:calc(var(--sa) + 150px);z-index:7;width:252px;max-width:calc(100vw - 16px);background:var(--pn);border:1px solid var(--ln);border-radius:8px;box-shadow:inset 0 1px #ffffff1c,0 6px 18px #0007;color:var(--tx,#e6edf3);font:12px/1.35 system-ui,-apple-system,"Segoe UI",sans-serif;user-select:none;-webkit-user-select:none}
#atcP .ah{display:flex;align-items:center;gap:6px;padding:5px 7px;cursor:pointer}
#atcP .ah b{color:#7fe3ff;letter-spacing:.08em;font-size:12px}
#atcP .ah .sum{flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:#cfe3f1;font-variant-numeric:tabular-nums}
#atcP .dot{width:8px;height:8px;border-radius:50%;background:#5b6773;flex:none}
#atcP .dot.ok{background:#3ddc84;box-shadow:0 0 6px #3ddc84}#atcP .dot.wn{background:#ffb020}#atcP .dot.bd{background:#f87171}
#atcP .ab{padding:0 7px 7px;display:none}#atcP.open .ab{display:block}
#atcP .gr{display:grid;grid-template-columns:auto 1fr;gap:1px 8px;margin:2px 0 5px}
#atcP .gr span:nth-child(odd){color:#8aa0b3}#atcP .gr span:nth-child(even){text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#atcP .lg{background:#0008;border:1px solid #ffffff14;border-radius:5px;padding:4px 5px;max-height:104px;overflow-y:auto;font-size:11px;user-select:text;-webkit-user-select:text}
#atcP .lg div{margin:1px 0}#atcP .lg .A{color:#9be7ff}#atcP .lg .P{color:#c4f5c9}#atcP .lg .S{color:#ffd27a}#atcP .lg .W{color:#ff9d9d}
#atcP .lg i{color:#7d8c99;font-style:normal;margin-right:3px}
#atcP .rq{display:flex;flex-wrap:wrap;gap:4px;margin-top:5px}
#atcP .rq button,#atcP .ah button{font-size:11px;padding:5px 7px;min-height:28px;border-radius:5px}
#atcP .rq button.rb{box-shadow:inset 0 -3px #ffb020}
#atcP .nt{color:#8aa0b3;font-size:10.5px;margin-top:4px}
#atcP.off .ab .gr,#atcP.off .ab .lg,#atcP.off .ab .rq{opacity:.45;pointer-events:none}
body.mob #atcP{width:236px;font-size:11.5px}body.mob #atcP .rq button{min-height:34px;padding:6px 8px}
"""#),
    (name: "css/11-atc-taxi.css", id: "", text: #"""
#atcTx{margin-top:5px;padding:4px 6px;border-radius:5px;background:#0b2a1a;border:1px solid #22e06b55;font-size:11px;display:none;font-variant-numeric:tabular-nums}
#atcTx.show{display:block}#atcTx b{color:#7dffb0}#atcTx .ty{color:#ffe066}#atcTx .tr{color:#ff8a8a}#atcTx .tw{color:#ffb020}
"""#),
    (name: "css/12-atc-comm.css", id: "", text: #"""
#atcCm{margin-top:6px;position:relative}
#atcCm .tb{display:flex;gap:4px;margin-bottom:4px}
#atcCm .tb button{display:flex;align-items:center;justify-content:center;gap:4px;font-size:10.5px;padding:3px 6px;min-height:24px;border-radius:5px;flex:1}
#atcCm .ir{display:flex;gap:4px;align-items:stretch}
#atcIn{flex:1;min-width:0;background:#06101a;color:#e6edf3;border:1px solid #ffffff2a;border-radius:5px;padding:5px 7px;font:12px system-ui,sans-serif;outline:none;user-select:text;-webkit-user-select:text}
#atcIn:focus{border-color:#7fe3ff}
#atcCm .ir button{display:flex;align-items:center;justify-content:center;gap:3px;min-width:34px;padding:4px 6px;border-radius:5px;font-size:12px}
#atcMic.rec{background:#5b1111;box-shadow:inset 0 -3px #f87171;animation:atcRec 1s infinite}@keyframes atcRec{50%{opacity:.55}}
#atcSg{position:absolute;left:0;right:0;top:100%;margin-top:2px;background:#0b1520;border:1px solid #7fe3ff55;border-radius:6px;box-shadow:0 8px 20px #000a;z-index:30;max-height:230px;overflow-y:auto;display:none}
#atcSg.open{display:block}
#atcSg div{padding:6px 8px;cursor:pointer;font-size:12px;border-bottom:1px solid #ffffff0d;display:flex;justify-content:space-between;gap:6px}
#atcSg div.on{background:#123447}#atcSg div.dis{opacity:.42;cursor:not-allowed}
#atcSg mark{background:none;color:#ffe066;font-weight:700}#atcSg small{color:#8aa0b3;white-space:nowrap}
#atcHint{font-size:10.5px;min-height:13px;margin-top:3px;color:#8aa0b3}#atcHint.bad{color:#ff9d9d}#atcHint.ok{color:#7dffb0}
#atcP .lg{max-height:132px}#atcP .lg .ko{display:block;color:#9fb3c4;font-size:10.5px;margin-left:12px}
body.mob #atcIn{font-size:16px}body.mob #atcSg div{min-height:38px;align-items:center;font-size:13px}body.mob #atcCm .ir button{min-width:40px}
"""#),
    (name: "css/13-wx-path.css", id: "", text: #"""
/* ===== TURN 5: 기상 · 경사 활주로 유도로 · 비행 경로 평활화 ===== */
#atcWx{display:flex;align-items:center;gap:6px;flex-wrap:wrap;font-size:11.5px;line-height:1.35}
#atcWx .wxi{width:16px;height:16px;flex:none;color:#7dd3fc}
#atcWx .wxt{flex:1;min-width:150px}
#atcWx .wxt small{display:block;opacity:.6;font-size:10px}
#atcWx button{font:inherit;font-size:11px;padding:3px 8px;border-radius:6px;border:1px solid rgba(125,211,252,.35);background:rgba(15,40,60,.6);color:#d8ecf7;cursor:pointer;min-height:28px}
#fpInfo{position:fixed;left:50%;top:58px;transform:translateX(-50%);z-index:30;pointer-events:none;background:rgba(6,18,28,.72);color:#d8ecf7;border:1px solid rgba(56,189,248,.35);border-radius:8px;padding:4px 10px;font:600 12px/1.35 system-ui,sans-serif;white-space:nowrap;display:none;align-items:center;gap:8px}
#fpInfo svg{width:15px;height:15px;color:#facc15;flex:none}
#fpInfo b{color:#facc15;font-weight:700}
#fpInfo .w{color:#fda4af}
@media (max-width:640px){#fpInfo{top:50px;font-size:10.5px;padding:3px 7px;max-width:94vw;overflow:hidden;text-overflow:ellipsis}}
"""#),
    (name: "css/20-pad-os.css", id: "", text: #"""
/* ===== Flight Pad OS (Turn 6) ===== */
#tabF{width:min(680px,100%);height:min(500px,calc(100vh - 24px - var(--sa,0px) - var(--sb,0px)));border-radius:34px;padding:11px;background:linear-gradient(145deg,#2b2f35,#0c0d0f 40%,#16181b);box-shadow:0 0 0 1.5px #4a4f57,inset 0 0 0 2px #000,0 24px 60px #000d}
#tabS.os{--fz:1;--bg1:#0b1d3a;--bg2:#3a1f5d;--bg3:#0f4c5c;--fg:#f5f7fa;--sub:#ffffffa6;--card:#ffffff1a;--card2:#ffffff12;--line:#ffffff26;--acc:#0a84ff;border-radius:24px;font:400 calc(13px*var(--fz))/1.35 -apple-system,BlinkMacSystemFont,"SF Pro Text","Pretendard","Apple SD Gothic Neo","Noto Sans KR",system-ui,sans-serif;color:var(--fg);
 background:radial-gradient(120% 90% at 10% 0%,var(--bg3) 0%,#0000 55%),radial-gradient(90% 80% at 100% 100%,var(--bg2) 0%,#0000 60%),linear-gradient(165deg,var(--bg1),#071022);letter-spacing:-.01em;position:relative}
#tabS.os.lt{--bg1:#e9eef7;--bg2:#f4dff0;--bg3:#d6f0f4;--fg:#111418;--sub:#3c4350b0;--card:#ffffffc4;--card2:#ffffff9e;--line:#0000001a;color:var(--fg)}
#tabS.os .sb{display:flex;align-items:center;justify-content:space-between;padding:8px 18px 2px;font:600 calc(12px*var(--fz))/1 -apple-system,system-ui,sans-serif;opacity:1;position:relative;height:22px}
#tabS.os .sb .ck{display:flex;align-items:center;gap:5px}#tabS.os .sb #tabDot{width:7px;height:7px;border-radius:50%;display:none}
#tabS.os .sb #tabDot.board{display:block;background:#ff9f0a;box-shadow:0 0 6px #ff9f0a}#tabS.os .sb #tabDot.arr{display:block;background:#30d158;box-shadow:0 0 6px #30d158;animation:pdBl 1.2s infinite}
@keyframes pdBl{50%{opacity:.25}}
#tabS.os .sb .isl{position:absolute;left:50%;top:6px;transform:translateX(-50%);width:86px;height:20px;border-radius:12px;background:#000}
#tabS.os .sb .ri{display:flex;align-items:center;gap:5px}#tabS.os .sb .ri svg{height:11px;width:auto}#tabS.os .sb .ri svg:last-child{height:12px}#tabS.os .sb .ri b{font-weight:600;font-size:.92em}
#tabS.os .hd{padding:6px 12px 6px;font:700 calc(17px*var(--fz))/1.2 -apple-system,system-ui,sans-serif;min-height:34px}
#tabS.os.hm0 .hd{min-height:0;height:0;padding:0;overflow:hidden}
#tabS.os .hd button{width:32px;height:32px;padding:0;border-radius:50%;background:var(--card2);border:0;color:var(--fg);display:flex;align-items:center;justify-content:center}
#tabS.os .hd button svg{width:17px;height:17px}
#tabS.os #tabB{padding:4px 16px 10px;font-size:1em}
#tabS.os .hm{width:120px;height:5px;border-radius:3px;background:var(--fg);opacity:.55;margin:6px auto 8px}
/* 홈 */
#tabB .home{display:flex;flex-direction:column;min-height:100%;gap:14px;padding-top:6px}
#tabB .wg{display:grid;grid-template-columns:1fr 1.35fr;gap:12px}
#tabB .wg>div{border-radius:22px;padding:12px 14px;background:var(--card);backdrop-filter:blur(18px);-webkit-backdrop-filter:blur(18px);border:1px solid var(--line);min-width:0}
#tabB .clk b{display:block;font:200 calc(40px*var(--fz))/1 -apple-system,system-ui,sans-serif;letter-spacing:-.02em}#tabB .clk small{color:var(--sub)}
#tabB .bkw{cursor:pointer;display:flex;flex-direction:column;justify-content:space-between;gap:4px}#tabB .bkw small{color:var(--sub);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#tabB .bkw .rt{display:flex;align-items:center;gap:8px;font:700 calc(24px*var(--fz))/1.1 -apple-system,system-ui,sans-serif}#tabB .bkw .rt svg{width:18px;height:18px;transform:rotate(90deg);opacity:.8;flex:none}
#tabB .bkw.board{box-shadow:inset 0 0 0 1.5px #ff9f0a88}#tabB .bkw.arr{box-shadow:inset 0 0 0 1.5px #30d158aa}
#tabB .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(76px,1fr));gap:14px 8px;align-content:start;flex:1}
#tab #tabB .app{all:unset;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:6px;font-size:calc(11.5px*var(--fz));color:var(--fg);-webkit-tap-highlight-color:transparent}
#tabB .app i{position:relative;width:58px;height:58px;border-radius:15px;display:flex;align-items:center;justify-content:center;color:#fff;background:linear-gradient(160deg,var(--b),var(--a));box-shadow:0 4px 12px #0005,inset 0 1px 0 #ffffff40;transition:transform .12s}
#tabB .app i svg{width:30px;height:30px;filter:drop-shadow(0 1px 1px #0003)}#tabB .app:active i{transform:scale(.9);filter:brightness(.85)}
#tabB .app em{position:absolute;top:-5px;right:-5px;min-width:18px;height:18px;padding:0 5px;box-sizing:border-box;border-radius:9px;background:#ff3b30;color:#fff;font:700 11px/18px system-ui;text-align:center;box-shadow:0 0 0 2px #0006}
#tabB .app em:empty{min-width:12px;width:12px;height:12px;padding:0;top:-3px;right:-3px}
#tabB .app span{text-shadow:0 1px 2px #0006;white-space:nowrap}#tabS.lt #tabB .app span{text-shadow:none}
#tabB .dock{display:flex;justify-content:center;gap:22px;padding:10px 18px;margin:0 auto 2px;border-radius:28px;background:var(--card2);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);border:1px solid var(--line)}
#tabB .dock .app i{width:54px;height:54px;border-radius:14px}
/* 카드/공통 (기존 페이지도 OS 톤으로) */
#tabS.os #tabB .cd{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:13px 14px;backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px)}
#tabS.os #tabB .kv b{font-size:1.08em}#tabS.os #tabB small{color:var(--sub)}
#tabS.os #tab button,#tabS.os #tabB button:not(.app){border-radius:12px;background:var(--card2);border:1px solid var(--line);color:var(--fg)}
#tabS.os #tabB .go{background:var(--acc)!important;border-color:transparent!important;color:#fff!important;border-radius:14px;font-weight:700}
#tabS.os #tabB .go.cx{background:#ff3b30!important}
#tabS.os #tabB .stt{color:#ff9f0a}#tabS.os #tabB .ds{color:#30d158}
#tabB .nr{display:flex;align-items:center;gap:6px;margin:2px 0 6px 64px;padding:5px 12px!important;font-size:.95em}#tabB .nr svg{width:16px;height:16px;color:var(--acc)}
#tabB .kv small.eta{display:block;font-size:.82em}
/* 이력 */
#tabB .hs .sum{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-bottom:10px}#tabB .hs .sum>div{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:10px 12px}
#tabB .hs .sum b{display:block;font-size:1.35em}#tabB .p{color:#30d158}#tabB .m{color:#ff6b5e}
#tabB .hs .it{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:10px 12px;margin-bottom:8px}
#tabB .hs .r1{display:flex;align-items:center;gap:8px;font-size:1.15em}#tabB .hs .r1 svg{width:15px;height:15px;transform:rotate(90deg);opacity:.7}#tabB .hs .r1 span{margin-left:auto;font-size:.8em;color:var(--sub)}
#tabB .hs .kv{margin-top:6px}
/* 설정 */
#tabB .st .grp{background:var(--card);border:1px solid var(--line);border-radius:16px;margin-bottom:12px;overflow:hidden}
#tabB .st .gl{font-size:.78em;text-transform:uppercase;letter-spacing:.06em;color:var(--sub);padding:9px 14px 2px}
#tabB .st .row{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:9px 14px;border-top:1px solid var(--line)}#tabB .st .gl+.row{border-top:0}
#tabB .seg{display:flex;padding:2px;border-radius:10px;background:var(--card2);gap:2px}
#tabS.os #tabB .seg button{border:0;background:transparent;padding:5px 10px;border-radius:8px;font-size:.92em;min-height:0}
#tabS.os #tabB .seg button.on{background:var(--acc);color:#fff}
#tabB .sm{padding:4px 12px!important}
/* 날씨 앱 */
#tabB .wxc{display:flex;gap:12px;align-items:center;margin-bottom:8px}#tabB .wxc .wi{color:#ffd60a;flex:none}#tabB .wxc b{display:block;font-size:1.1em}#tabB .wxc small{display:block}
#tabB small.mt,#wxPn small.mt{font-family:ui-monospace,Menlo,monospace;font-size:.78em;opacity:.8;word-break:break-all}
/* 상단 메뉴 Flight Pad 배지 */
#tbt{position:relative}#tbt.bdg::after{content:'';position:absolute;top:3px;right:3px;width:8px;height:8px;border-radius:50%;background:#ff9f0a;box-shadow:0 0 0 2px #0008}
#tbt.bdg.arr::after{background:#30d158;animation:pdBl 1.2s infinite}
/* ===== 날씨 패널 / 안내 ===== */
#wxPn{position:fixed;right:calc(var(--sr,0px) + 12px);top:calc(var(--st,0px) + 56px);z-index:60;width:min(330px,calc(100vw - 24px));max-height:calc(100vh - 80px);overflow:auto;padding:12px;border-radius:20px;
 background:rgba(22,26,32,.86);backdrop-filter:blur(22px) saturate(1.4);-webkit-backdrop-filter:blur(22px) saturate(1.4);border:1px solid #ffffff22;color:#f5f7fa;box-shadow:0 18px 40px #0008;font:13px/1.35 -apple-system,system-ui,"Pretendard",sans-serif}
#wxPn[hidden]{display:none}#wxPn .hd{display:flex;align-items:center;justify-content:space-between;margin-bottom:8px}#wxPn .hd b{font-size:16px}
#wxPn button{min-height:0;border-radius:10px;background:#ffffff18;border:1px solid #ffffff22;color:#fff;padding:5px 10px;font-size:12px;box-shadow:none}
#wxPn .hd button{width:28px;height:28px;padding:0;border-radius:50%;display:flex;align-items:center;justify-content:center}
#wxPn .seg{display:flex;gap:2px;padding:2px;border-radius:11px;background:#ffffff14;margin-bottom:8px}#wxPn .seg button{flex:1;border:0;background:transparent}#wxPn .seg button.on{background:#0a84ff}
#wxPn .chips{display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin-bottom:8px}#wxPn .chips button{display:flex;flex-direction:column;align-items:center;gap:3px;padding:8px 4px}#wxPn .chips button.on{background:#0a84ff;border-color:#0a84ff}
#wxPn .nt{font-size:11.5px;opacity:.7;margin-bottom:8px}
#wxPn .now{display:flex;gap:10px;align-items:center;padding:10px;border-radius:14px;background:#ffffff12;margin-bottom:8px}#wxPn .now>svg{color:#ffd60a;flex:none}#wxPn .now b{display:block}#wxPn .now small{display:block;opacity:.8}
#wxPn .rows .r{display:flex;align-items:center;gap:8px;padding:7px 2px;border-top:1px solid #ffffff18}#wxPn .rows .r span{flex:1}#wxPn .rows b{min-width:46px;text-align:right}#wxPn b.g{color:#30d158}#wxPn b.w{color:#ff9f0a}
#wxPn button:disabled{opacity:.4}
#wxAdv{position:fixed;left:50%;transform:translateX(-50%);top:calc(var(--st,0px) + 100px);z-index:14;display:flex;flex-direction:column;gap:4px;cursor:pointer}
#wxAdv[hidden]{display:none}#wxAdv>div{display:flex;align-items:center;gap:7px;padding:6px 12px;border-radius:12px;background:rgba(40,28,6,.88);border:1px solid #ffb020;color:#ffd48a;font:700 12.5px system-ui,sans-serif;backdrop-filter:blur(8px)}
#wxAdv>div.ice{background:rgba(6,26,44,.88);border-color:#64d2ff;color:#bfeaff}
#tbwx.on,#tbmc.on{background:#0a84ff55}
body.inmenu #wxAdv,body.inmenu #wxPn{display:none}
/* 경제 모델 (Turn 6b) */
#tabB .eco6 .row6{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:6px}
#tabB .eco6 .kv small{display:block;font-size:.8em;font-weight:400}
#stb .r.eco small{opacity:.75;font-size:11px}
"""#),
    (name: "css/30-mcdu.css", id: "", text: #"""
/* ===== MCDU 전체 화면 (태블릿형) ===== */
#mcX{position:fixed;inset:0;z-index:9050;display:flex;align-items:center;justify-content:center;background:rgba(0,0,0,.55);padding:10px;touch-action:none;backdrop-filter:blur(3px)}
#mcX[hidden]{display:none}
#mcX .dev{width:min(560px,100%);max-height:calc(100vh - 20px);overflow:auto;padding:12px 14px 16px;border-radius:26px;background:linear-gradient(160deg,#3a4046,#23272b 45%,#1a1d20);box-shadow:0 0 0 1.5px #555c63,inset 0 1px 0 #ffffff22,0 24px 60px #000c;color:#e9edf0;font:12px system-ui,-apple-system,sans-serif}
#mcX .top{display:flex;align-items:center;gap:10px;margin-bottom:8px}#mcX .top b{font:800 15px/1 system-ui;letter-spacing:.12em}#mcX .top small{flex:1;opacity:.55;font-size:11px}
#mcX button{min-height:0;box-shadow:none;margin:0;font:700 12px/1.05 system-ui,sans-serif;color:#eef2f4;border-radius:6px;border:1px solid #0a0c0d;background:linear-gradient(#4a5258,#2f353a);box-shadow:inset 0 1px 0 #ffffff26,0 2px 0 #0008;padding:0;display:flex;align-items:center;justify-content:center;cursor:pointer;-webkit-tap-highlight-color:transparent}
#mcX button:active{transform:translateY(1px);box-shadow:inset 0 1px 3px #000a}
#mcX .top button{width:32px;height:32px;border-radius:50%}
#mcX .mid{display:grid;grid-template-columns:34px 1fr 34px;gap:8px;align-items:stretch}
#mcX .lsk{display:flex;flex-direction:column;justify-content:space-around;padding:30px 0 34px}#mcX .lsk button{height:22px;border-radius:4px}
#mcX .scr{background:#020604;border-radius:6px;box-shadow:inset 0 0 0 3px #000,inset 0 0 22px #000;padding:8px 10px 6px;font:700 clamp(12px,3.2vw,16px)/1.25 ui-monospace,"SF Mono",Menlo,Consolas,monospace;min-height:330px;display:flex;flex-direction:column}
#mcX .scr .t{text-align:center;color:#fff;margin-bottom:2px;position:relative}#mcX .scr .t span{position:absolute;right:0;font-size:.8em}
#mcX .scr .ln{display:flex;justify-content:space-between;white-space:pre;min-height:1.25em}#mcX .scr .ln.s{font-size:.72em;font-weight:500;color:#e2e2e2;min-height:1.15em;line-height:1.3}
#mcX .scr .sp{margin-top:auto;color:#fff;min-height:1.3em;white-space:pre}#mcX .scr .sp.m{color:#ffb020}#mcX .scr .sp i{display:inline-block;width:.6em;height:1em;background:#fff;vertical-align:-.15em;animation:mcB 1s steps(1) infinite}
@keyframes mcB{50%{opacity:0}}
#mcX .scr .off{margin:auto;text-align:center;color:#ffb020}#mcX .scr .off small{color:#aaa;font:500 11px system-ui}
#mcX .fk{display:grid;grid-template-columns:repeat(7,1fr);gap:6px;margin:12px 0 10px}#mcX .fk button{height:36px;font-size:10.5px}
#mcX .kb{display:grid;grid-template-columns:3fr 6fr;gap:12px}#mcX .num{display:grid;grid-template-columns:repeat(3,1fr);gap:6px}#mcX .alp{display:grid;grid-template-columns:repeat(5,1fr);gap:6px}
#mcX .num button,#mcX .alp button{height:32px;border-radius:50%;aspect-ratio:auto;font-size:13px}#mcX .alp button{border-radius:7px}
#mcX .alp .clr{background:linear-gradient(#6b5a2e,#4a3d1c)}
@media(max-width:520px){#mcX .fk{grid-template-columns:repeat(5,1fr)}#mcX .kb{grid-template-columns:1fr}#mcX .scr{min-height:270px}}
@media(max-height:560px){#mcX .mid{grid-row:2/4}#mcX .dev{display:grid;grid-template-columns:1.1fr 1fr;gap:12px;align-items:start;width:min(900px,100%)}#mcX .top{grid-column:1/-1;margin:0}#mcX .fk{margin-top:0;grid-template-columns:repeat(5,1fr)}#mcX .scr{min-height:250px}}
"""#),
]
