//
//  AudioManager.swift
//  MahjongPhysicsArena
//
//  Procedural sound effects synthesised at runtime with AVAudioEngine —
//  no external audio assets. Each effect is a short PCM buffer (a shaped
//  sine / noise burst) generated once and played on demand. Keeps the app
//  asset-free while giving placement, collision and win/lose feedback.
//

import AVFoundation

final class AudioManager {

    static let shared = AudioManager()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private var enabled = true
    private var started = false

    private init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        prebuild()
    }

    /// Builds all effect buffers up front so playback has no latency.
    private func prebuild() {
        buffers["place"]  = tone(freqs: [420, 560], duration: 0.10, decay: 26, gain: 0.35)
        buffers["snap"]   = tone(freqs: [680, 900], duration: 0.08, decay: 34, gain: 0.30)
        buffers["click"]  = tone(freqs: [320], duration: 0.05, decay: 40, gain: 0.22)
        buffers["clack"]  = noiseBurst(duration: 0.07, decay: 38, gain: 0.30)   // collision
        buffers["win"]    = arpeggio([523, 659, 784, 1047], step: 0.09, gain: 0.34)
        buffers["lose"]   = arpeggio([440, 392, 330, 262], step: 0.10, gain: 0.30)
        buffers["select"] = tone(freqs: [880], duration: 0.06, decay: 30, gain: 0.20)
    }

    func setEnabled(_ on: Bool) { enabled = on }

    /// Starts the audio engine lazily on first play (after a user action),
    /// which is the right time to activate the audio session.
    private func startIfNeeded() {
        guard !started else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            player.play()
            started = true
        } catch {
            enabled = false   // fail silently — audio is non-essential
        }
    }

    func play(_ name: String) {
        guard enabled, let buf = buffers[name] else { return }
        startIfNeeded()
        guard started else { return }
        player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
    }

    // MARK: - Synthesis

    /// A short additive-sine tone with exponential decay.
    private func tone(freqs: [Double], duration: Double, decay: Double, gain: Double) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let n = AVAudioFrameCount(sr * duration)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n)!
        buf.frameLength = n
        let ptr = buf.floatChannelData![0]
        for i in 0..<Int(n) {
            let t = Double(i) / sr
            var s = 0.0
            for f in freqs { s += sin(2 * Double.pi * f * t) }
            s /= Double(freqs.count)
            let env = exp(-decay * t)
            ptr[i] = Float(s * env * gain)
        }
        return buf
    }

    /// A filtered noise burst for collision "clack".
    private func noiseBurst(duration: Double, decay: Double, gain: Double) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let n = AVAudioFrameCount(sr * duration)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n)!
        buf.frameLength = n
        let ptr = buf.floatChannelData![0]
        var prev: Double = 0
        for i in 0..<Int(n) {
            let t = Double(i) / sr
            let white = Double.random(in: -1...1)
            // simple low-pass to soften the noise
            prev = prev * 0.6 + white * 0.4
            let env = exp(-decay * t)
            ptr[i] = Float(prev * env * gain)
        }
        return buf
    }

    /// A rising/falling arpeggio for win/lose stings.
    private func arpeggio(_ freqs: [Double], step: Double, gain: Double) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let total = step * Double(freqs.count)
        let n = AVAudioFrameCount(sr * total)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n)!
        buf.frameLength = n
        let ptr = buf.floatChannelData![0]
        for i in 0..<Int(n) {
            let t = Double(i) / sr
            let idx = min(freqs.count - 1, Int(t / step))
            let localT = t - Double(idx) * step
            let f = freqs[idx]
            let env = exp(-18 * localT)
            ptr[i] = Float(sin(2 * Double.pi * f * t) * env * gain)
        }
        return buf
    }
}
