import Foundation

/* ===== 계기 숫자 갱신 최적화 =====
 - hud() 는 매 프레임 SPEED·ALT·V/S·HDG·FUEL·경고 문구의 textContent 를 다시 쓴다. 값이 같아도 글자 노드가 새로 만들어져
   스타일 재계산이 일어난다. 같은 글자면 쓰지 않도록 해당 요소의 textContent 만 감싼다(화면 결과는 동일).
 - 현재 글자 노드와 비교하므로 다른 곳에서 내용을 바꿔도 어긋나지 않는다. `?nohudcache` 로 끈다.
 네이티브: 원본의 요소별 textContent 가로채기(같은 글자면 쓰지 않음)와 같은 동작이 Platform/DOM.swift 의 El.textContent 설정자에
 모든 요소에 대해 내장돼 있다(`kids.count == 1 && 글자 노드 && 같은 값이면 return`). 따라서 별도 후킹은 필요 없다. */
func ext64_initHudCache() {
    // 내장 동작 사용 (Platform/DOM.swift El.textContent)
}
