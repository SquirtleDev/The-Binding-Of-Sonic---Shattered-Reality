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
        set { UserDefaults.standard.set(newValue, forKey: "ssr.muted")
              player.volume = newValue ? 0 : 0.9
              musicPlayer.volume = newValue ? 0 : 0.32 }
    }
    private init() {}
    func start() {
        guard !started else { return }
        started = true
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        engine.attach(player); engine.attach(musicPlayer)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.connect(musicPlayer, to: engine.mainMixerNode, format: format)
        player.volume = muted ? 0 : 0.9
        musicPlayer.volume = muted ? 0 : 0.32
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
    func startMusic(chapter: Int) {
        guard started else { return }
        musicPlayer.stop()
        // Genesis-style arpeggio loops; root/scale shift per chapter.
        let roots: [Double] = [261.6, 220.0, 196.0]
        let root = roots[min(2, max(0, chapter - 1))]
        let scale: [Double] = [1, 1.25, 1.5, 2, 1.5, 1.25, 1.5, 2.5, 2, 1.5, 1.25, 1, 0.75, 1, 1.25, 1.5]
        let sr = 44100.0, noteDur = chapter == 3 ? 0.19 : 0.16
        let frames = AVAudioFrameCount(sr * noteDur * Double(scale.count) * 2)
        guard let buf = AVAudioPCMBuffer(pcmFormat: AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!,
                                         frameCapacity: frames),
              let data = buf.floatChannelData?[0] else { return }
        buf.frameLength = frames
        for i in 0..<Int(frames) {
            let t = Double(i) / sr
            let idx = Int(t / noteDur) % scale.count
            let bass = idx % 4 == 0
            let f = root * scale[idx] * (bass ? 0.5 : 1)
            let local = t.truncatingRemainder(dividingBy: noteDur) / noteDur
            let env = Float(1.0 - local * 0.7)
            let phase = (t * f).truncatingRemainder(dividingBy: 1)
            data[i] = (phase < 0.5 ? 0.20 : -0.20) * env
        }
        musicPlayer.scheduleBuffer(buf, at: nil, options: .loops, completionHandler: nil)
        musicPlayer.play()
    }
}
