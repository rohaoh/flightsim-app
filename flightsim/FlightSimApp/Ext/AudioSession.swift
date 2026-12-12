import Foundation
#if canImport(AVFoundation) && !os(macOS)
import AVFoundation
#endif
#if canImport(MediaPlayer)
import MediaPlayer
#endif

/* 게임 시작하면 스피커(미디어 재생) 채널을 차지하고, 창을 떠났다 돌아와도 다시 차지한다. (통화/수신기 경로가 아니라 스피커)
   - 원본: navigator.audioSession.type='playback' + 소리 없는 오디오 반복 재생으로 세션 유지.
   - 네이티브: AVAudioSession 카테고리 .playback (iOS/iPadOS) + 오디오 엔진/컨텍스트 재개. (macOS 는 세션 개념 없음)
   - 화면이 다시 보이거나 포커스가 돌아오거나 오디오가 멈추면(suspended/interrupted) 즉시 되살림
   ?noaudiosession 로 끔. */
final class AUDIOCLAIMT {
    var claimedV = false
    func on() -> Bool { return claimedV }
    func claim() {
        session()
        snd.initAudio()
        if let c = snd.c, c.state != "running" { c.resume(); snd.driver.start(c) }
        if let c = snd.c, !acSAttached { acSAttached = true; c.addEventListener("statechange") { [unowned self] in
            if self.claimedV, let c2 = snd.c, c2.state != "running" { setTimeout({ if !document.hidden { self.claim() } }, 150) } } }
        media()
        claimedV = true
    }
    /// navigator.mediaSession: 잠금 화면/제어 센터에 'FlightSim' 으로 표시
    private func media() {
        #if canImport(MediaPlayer)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [MPMediaItemPropertyTitle: "FlightSim", MPMediaItemPropertyArtist: "FlightSim", MPNowPlayingInfoPropertyPlaybackRate: 1.0]
        #endif
    }
    private var acSAttached = false
    private func session() {
        #if canImport(AVFoundation) && !os(macOS)
        let s = AVAudioSession.sharedInstance()
        if s.category != .playback { try? s.setCategory(.playback, mode: .default, options: []) }
        try? s.setActive(true)
        #endif
    }
}
let AUDIOCLAIM = AUDIOCLAIMT()
func ext59_initAudioSession() {
    if rxT("[?&]noaudiosession", Query.search) { return }
    // 게임 시작(메뉴의 시작 버튼) 때 자동으로
    let m0 = menuStart
    menuStart = { free in AUDIOCLAIM.claim(); m0(free) }
    // 창으로 돌아오거나 입력이 있을 때마다 다시 확인
    let back: (Ev) -> Void = { _ in if AUDIOCLAIM.claimedV && !document.hidden { AUDIOCLAIM.claim() } }
    document.addEventListener("visibilitychange", back); addEventListener("pageshow", back); addEventListener("focus", back)
    for t in ["pointerdown", "touchend", "keydown"] { addEventListener(t, capture: true, back) }
    setInterval({ if AUDIOCLAIM.claimedV && !document.hidden && (snd.c != nil && snd.c!.state != "running") { AUDIOCLAIM.claim() } }, 2000)
}
