// ext/89-helpfind.js 변환
/* ===== 조작 안내 검색 + 함께 비행/이어하기 항목 =====
 조작 안내(#hp) 맨 위에 검색 칸을 달아 글자가 든 항목만 보여 주고(해당 묶음은 자동으로 펼침), 새 기능(함께 비행·이어하기) 설명 묶음을 더한다. 기존 안내 글은 바꾸지 않는다. `?nohelpfind` 로 끈다. */
import Foundation

func ext89h_initHelpFind() {
    if rxT("[?&]nohelpfind", Query.search) { return }
    guard let hp = document.getElementById("hp"), let box = hp.firstElementChild else { return }
    if document.getElementById("hpQ") != nil { return }
    let ex = document.createElement("details")
    var h = "<summary>함께 비행 · 이어하기</summary>"
    h += "<p><b>함께 비행</b> 시작 화면의 함께 비행에서 방을 만들고 QR이나 코드로 초대해요. 같은 와이파이의 기기끼리 한 기체를 함께 타요. 권장 인원은 방장 포함 4명이에요.</p>"
    h += "<p><b>방장 넘기기</b> 방 화면에서 참가자 옆 '방장 넘기기'를 누르면 비행 상태가 그대로 넘어가요. 방장이 갑자기 끊기면 번호가 낮은 참가자가 자동으로 이어받아요.</p>"
    h += "<p><b>조종권·역할</b> 방장은 참가자에게 조종권(또는 스로틀·버튼만)을 넘길 수 있어요. 부기장 역할은 기어·플랩·스포일러·트림·브레이크를 직접 조작해요.</p>"
    h += "<p><b>핑</b> 화면 왼쪽 위 '핑 찍기'를 누르면 화면 가운데가 가리키는 곳에 12초 동안 빛기둥이 모두에게 보여요.</p>"
    h += "<p><b>이어하기</b> 비행 중에는 5초마다 자동 저장돼요. 시작 화면의 '저장한 비행 이어하기'로 같은 맵·위치에서 다시 시작해요.</p>"
    ex.innerHTML = h
    let last = box.querySelectorAll("details")
    if let l = last.last { l.after(ex) } else { box.appendChild(ex) }
    let q = document.createElement("input"); q.id = "hpQ"; q.type = "search"; q.placeholder = "검색 (예: 착륙, 플랩, 핑)"
    q.style.cssText = "width:100%;box-sizing:border-box;margin:8px 0;padding:8px 10px;border-radius:8px;border:1px solid #ffffff30;background:#0b141d;color:#e6f6ff;font:14px system-ui,sans-serif"
    if let title = box.querySelector("b") { title.after(q); title.after(document.createElement("br")) }
    let none = document.createElement("p"); none.textContent = "일치하는 항목이 없어요"; none.style.display = "none"; box.appendChild(none)
    var open0: [ObjectIdentifier: Bool] = [:]
    q.oninput = { _ in
        let v = q.value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(); var hit = 0
        for d in box.querySelectorAll("details") {
            let key = ObjectIdentifier(d)
            if open0[key] == nil { open0[key] = d.open }
            if v.isEmpty { d.style.display = ""; d.open = open0[key]!; for p in d.querySelectorAll("p") { p.style.display = "" }; continue }
            var n = 0
            for p in d.querySelectorAll("p") { let m = p.textContent.lowercased().contains(v); p.style.display = m ? "" : "none"; if m { n += 1 } }
            let sm = (d.querySelector("summary")?.textContent.lowercased().contains(v)) ?? false
            if sm { for p in d.querySelectorAll("p") { p.style.display = "" } }
            d.style.display = (n != 0 || sm) ? "" : "none"; d.open = (n != 0 || sm); hit += (n != 0 || sm) ? 1 : 0
        }
        none.style.display = (!v.isEmpty && hit == 0) ? "" : "none"
    }
}
