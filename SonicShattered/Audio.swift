import AVFoundation

// Procedural chiptune audio: square-wave SFX + a looping arpeggio per
// chapter, synthesized live. No audio assets, no license issues.
final class GameAudio {
    static let shared = GameAudio()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let musicPlayer = AVAudioPlayerNode()
    private var started = false
    var muted: Bool {
        get { UserDefaults.standard.bool(forKey: "ssr.muted") }
        set { UserDefaults.standard.set(newValue, forKey: "ssr.muted"); applyVolumes() }
    }
    /// Persisted volume settings, 0...1 (default 1). These are normalized:
    /// 1.0 maps to the original mix levels (SFX 0.9, music 0.32), so a
    /// settings slider can bind straight to them without rebalancing.
    var musicVolume: Float {
        get { (UserDefaults.standard.object(forKey: "ssr.musicVolume") as? NSNumber)?.floatValue ?? 1 }
        set { UserDefaults.standard.set(min(1, max(0, newValue)), forKey: "ssr.musicVolume"); applyVolumes() }
    }
    var sfxVolume: Float {
        get { (UserDefaults.standard.object(forKey: "ssr.sfxVolume") as? NSNumber)?.floatValue ?? 1 }
        set { UserDefaults.standard.set(min(1, max(0, newValue)), forKey: "ssr.sfxVolume"); applyVolumes() }
    }
    private func applyVolumes() {
        player.volume = muted ? 0 : 0.9 * sfxVolume
        musicPlayer.volume = muted ? 0 : 0.32 * musicVolume
    }
    private init() {}
    func start() {
        guard !started else { return }
        started = true
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        engine.attach(player); engine.attach(musicPlayer)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.connect(musicPlayer, to: engine.mainMixerNode, format: format)
        applyVolumes()
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
        player.play(); musicPlayer.play()
    }
    private func tone(freq: Double, dur: Double, vol: Float = 0.5, slideTo: Double? = nil, square: Bool = true) -> AVAudioPCMBuffer? {
        let sr = 44100.0
        let frames = AVAudioFrameCount(sr * dur)
        guard let buf = AVAudioPCMBuffer(pcmFormat: AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!,
                                         frameCapacity: frames),
              let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        var phase = 0.0
        for i in 0..<Int(frames) {
            let t = Double(i) / sr
            let f = slideTo.map { freq + ($0 - freq) * (t / dur) } ?? freq
            phase += f / sr
            let env = Float(1.0 - t / dur)
            let wave: Float = square ? (phase.truncatingRemainder(dividingBy: 1) < 0.5 ? 1 : -1)
                                     : Float(sin(phase * 2 * .pi))
            data[i] = wave * vol * env * env
        }
        return buf
    }
    private func play(_ buf: AVAudioPCMBuffer?) {
        guard started, !muted, let buf else { return }
        player.scheduleBuffer(buf, completionHandler: nil)
    }
    func shoot() { play(tone(freq: 880, dur: 0.07, vol: 0.16, slideTo: 440)) }
    func hit() { play(tone(freq: 220, dur: 0.06, vol: 0.22, slideTo: 140)) }
    func kill() { play(tone(freq: 520, dur: 0.16, vol: 0.3, slideTo: 90)) }
    func hurt() { play(tone(freq: 160, dur: 0.22, vol: 0.45, slideTo: 70, square: false)) }
    func ring() { play(tone(freq: 1568, dur: 0.12, vol: 0.25)); play(tone(freq: 2093, dur: 0.18, vol: 0.18)) }
    func item() { for f in [659.0, 784, 988, 1319] { play(tone(freq: f, dur: 0.14, vol: 0.3)) } }
    func dash() { play(tone(freq: 300, dur: 0.16, vol: 0.25, slideTo: 1200, square: false)) }
    func bomb() { play(tone(freq: 90, dur: 0.45, vol: 0.6, slideTo: 35, square: false)) }
    func door() { play(tone(freq: 392, dur: 0.12, vol: 0.25)); play(tone(freq: 587, dur: 0.16, vol: 0.25)) }
    func boss() { for f in [110.0, 110, 165, 110, 220] { play(tone(freq: f, dur: 0.28, vol: 0.4, square: false)) } }
    func clear() { for f in [523.0, 659, 784] { play(tone(freq: f, dur: 0.16, vol: 0.28)) } }
    func buy() { play(tone(freq: 1047, dur: 0.1, vol: 0.3)); play(tone(freq: 1568, dur: 0.16, vol: 0.3)) }

    // MARK: - Event SFX
    private func seq(_ notes: [(freq: Double, dur: Double, vol: Float, slide: Double?, square: Bool)]) {
        for n in notes { play(tone(freq: n.freq, dur: n.dur, vol: n.vol, slideTo: n.slide, square: n.square)) }
    }
    /// Critical hit: bright metallic ping with a sparkle tail.
    func crit() {
        seq([(2093, 0.07, 0.32, 2637, true), (3136, 0.12, 0.26, 2093, true), (4186, 0.16, 0.16, nil, false)])
    }
    /// Chain lightning: rapid descending zaps.
    func chain() {
        seq([(1568, 0.05, 0.28, 784, true), (1319, 0.05, 0.26, 659, true),
             (1047, 0.05, 0.24, 523, true), (784, 0.10, 0.24, 262, true)])
    }
    /// Freeze: glassy high shimmer sliding down.
    func freeze() {
        seq([(2349, 0.14, 0.22, 1568, false), (1976, 0.16, 0.20, 1175, false), (1568, 0.22, 0.18, 784, false)])
    }
    /// Burn: low crackling whoosh.
    func burn() {
        seq([(196, 0.12, 0.34, 392, false), (147, 0.14, 0.32, 294, false), (110, 0.20, 0.30, 73, false)])
    }
    /// Special / super move activation: rising power arpeggio.
    func special() {
        seq([(523, 0.09, 0.30, nil, true), (659, 0.09, 0.30, nil, true),
             (784, 0.09, 0.30, nil, true), (1047, 0.22, 0.34, 1568, true)])
    }
    /// Slot machine: reel ticks then a payout jingle.
    func slot() {
        seq([(880, 0.04, 0.22, nil, true), (880, 0.04, 0.22, nil, true), (880, 0.04, 0.22, nil, true),
             (1047, 0.10, 0.30, nil, true), (1319, 0.10, 0.30, nil, true), (1568, 0.20, 0.32, nil, true)])
    }
    /// Devil deal: ominous low tritone sting.
    func devil() {
        seq([(110, 0.30, 0.42, nil, false), (156, 0.30, 0.38, nil, false), (110, 0.45, 0.42, 55, false)])
    }
    /// Challenge room start: horn-like call to arms.
    func challenge() {
        seq([(392, 0.14, 0.34, nil, true), (392, 0.14, 0.34, nil, true),
             (523, 0.14, 0.34, nil, true), (784, 0.30, 0.36, nil, true)])
    }
    /// Character select confirm: quick two-note blip up.
    func characterSelect() {
        seq([(784, 0.07, 0.28, nil, true), (1175, 0.14, 0.30, nil, true)])
    }
    func selectCharacter() { characterSelect() }

    // MARK: - Music
    enum MusicVariant { case chapter, boss, shop, title }

    /// Original API: normal chapter loop.
    func startMusic(chapter: Int) { startMusic(chapter: chapter, boss: false) }

    /// Boss fights get the faster, minor-key variant of the chapter loop.
    func startMusic(chapter: Int, boss: Bool) {
        startMusic(variant: boss ? .boss : .chapter, chapter: chapter)
    }

    func startBossMusic(chapter: Int = 1) { startMusic(variant: .boss, chapter: chapter) }
    func startShopMusic() { startMusic(variant: .shop, chapter: 1) }
    func startTitleMusic() { startMusic(variant: .title, chapter: 1) }
    func stopMusic() { musicPlayer.stop() }

    func startMusic(variant: MusicVariant, chapter: Int) {
        guard started else { return }
        musicPlayer.stop()
        // Genesis-style arpeggio loops; root/scale/tempo shift per variant
        // and chapter. Ratios are just-intonation-ish steps off the root.
        let roots: [Double] = [261.6, 220.0, 196.0, 174.6, 164.8]
        let chapterRoot = roots[min(roots.count - 1, max(0, chapter - 1))]
        let root: Double
        let scale: [Double]
        let noteDur: Double
        let duty: Double   // square-wave duty cycle (timbre)
        let leadVol: Float
        switch variant {
        case .chapter:
            root = chapterRoot
            scale = [1, 1.25, 1.5, 2, 1.5, 1.25, 1.5, 2.5, 2, 1.5, 1.25, 1, 0.75, 1, 1.25, 1.5]
            noteDur = chapter == 3 ? 0.19 : 0.16
            duty = 0.5; leadVol = 0.20
        case .boss:
            root = chapterRoot * 0.75
            scale = [1, 1, 1.189, 1, 1.5, 1.189, 1, 0.891, 1, 1, 1.189, 1.5, 2, 1.5, 1.189, 1]
            noteDur = 0.12
            duty = 0.25; leadVol = 0.24
        case .shop:
            root = 293.7
            scale = [1, 1.25, 1.5, 1.25, 1.125, 1.25, 1.5, 2, 1.5, 1.25, 1, 1.125, 1, 0.75, 1, 1.25]
            noteDur = 0.22
            duty = 0.5; leadVol = 0.15
        case .title:
            root = 261.6
            scale = [1, 1.5, 2, 1.5, 2.5, 2, 1.5, 1.25, 1, 1.25, 1.5, 2, 3, 2, 1.5, 1]
            noteDur = 0.20
            duty = 0.5; leadVol = 0.20
        }
        let sr = 44100.0
        let frames = AVAudioFrameCount(sr * noteDur * Double(scale.count) * 2)
        guard let buf = AVAudioPCMBuffer(pcmFormat: AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!,
                                         frameCapacity: frames),
              let data = buf.floatChannelData?[0] else { return }
        buf.frameLength = frames
        var leadPhase = 0.0, bassPhase = 0.0
        for i in 0..<Int(frames) {
            let t = Double(i) / sr
            let idx = Int(t / noteDur) % scale.count
            let f = root * scale[idx]
            leadPhase += f / sr
            // Bass line: root an octave down, walking on the bar quarters.
            let bassRatio: Double = [1, 1, 1.5, 1.25][(idx / 4) % 4]
            bassPhase += (root * 0.5 * bassRatio) / sr
            let local = t.truncatingRemainder(dividingBy: noteDur) / noteDur
            let env = Float(1.0 - local * 0.7)
            let lead: Float = leadPhase.truncatingRemainder(dividingBy: 1) < duty ? leadVol : -leadVol
            let bass: Float = Float(sin(bassPhase * 2 * .pi)) * 0.12
            data[i] = (lead + bass) * env
        }
        musicPlayer.scheduleBuffer(buf, at: nil, options: .loops, completionHandler: nil)
        musicPlayer.play()
    }
}
