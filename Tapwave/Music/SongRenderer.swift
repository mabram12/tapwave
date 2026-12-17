import Foundation

/// Offline software synth: renders a composed Song to mono PCM samples.
/// Everything is synthesised from oscillators and noise, so no audio assets are shipped.
enum SongRenderer {
    static let sampleRate: Double = 44_100

    private struct Noise {
        var s: UInt32 = 0x1234_5678
        mutating func next() -> Float {
            s ^= s << 13; s ^= s >> 17; s ^= s << 5
            return Float(s) / Float(UInt32.max) * 2 - 1
        }
    }

    private static func freq(_ midi: Int) -> Float {
        440 * powf(2, Float(midi - 69) / 12)
    }

    static func render(_ song: Song) -> [Float] {
        let sr = Float(sampleRate)
        let total = Int(song.duration * sampleRate)
        var mix = [Float](repeating: 0, count: total)
        var leadBus = [Float](repeating: 0, count: total)
        var noise = Noise()
        let twoPi = Float.pi * 2

        mix.withUnsafeMutableBufferPointer { out in
            leadBus.withUnsafeMutableBufferPointer { lead in
                for e in song.events {
                    let start = Int(e.time * sampleRate)
                    guard start < total else { continue }
                    let v = e.velocity

                    switch e.instrument {
                    case .kick:
                        let len = min(total - start, Int(0.4 * sr))
                        var phase: Float = 0
                        for i in 0..<len {
                            let t = Float(i) / sr
                            let f = 45 + 120 * expf(-t * 32)
                            phase += twoPi * f / sr
                            var s = sinf(phase) * expf(-t * 8)
                            if i < 90 { s += noise.next() * 0.3 * (1 - Float(i) / 90) }
                            out[start + i] += s * 0.85 * v
                        }

                    case .snare:
                        let len = min(total - start, Int(0.25 * sr))
                        var lp: Float = 0
                        for i in 0..<len {
                            let t = Float(i) / sr
                            let n = noise.next()
                            lp += (n - lp) * 0.6
                            let body = sinf(twoPi * 185 * t) * expf(-t * 28) * 0.35
                            out[start + i] += (lp * expf(-t * 17) * 0.45 + body) * v
                        }

                    case .hat, .openHat:
                        let open = e.instrument == .openHat
                        let len = min(total - start, Int((open ? 0.3 : 0.06) * sr))
                        var prev: Float = 0
                        let decay: Float = open ? 11 : 65
                        for i in 0..<len {
                            let t = Float(i) / sr
                            let n = noise.next()
                            let hp = n - prev
                            prev = n
                            out[start + i] += hp * expf(-t * decay) * 0.1 * v
                        }

                    case .bass:
                        let f = freq(e.midi)
                        let len = min(total - start, Int((e.duration + 0.04) * Double(sr)))
                        let noteLen = Float(e.duration)
                        var phase: Float = 0
                        var lp: Float = 0
                        for i in 0..<len {
                            let t = Float(i) / sr
                            phase += f / sr
                            if phase >= 1 { phase -= 1 }
                            let saw = phase * 2 - 1
                            let cutoff: Float = 0.04 + 0.18 * expf(-t * 14)
                            lp += (saw - lp) * cutoff
                            let sub = sinf(twoPi * phase)
                            var env: Float = min(1, t / 0.004)
                            if t > noteLen { env *= max(0, 1 - (t - noteLen) / 0.04) }
                            out[start + i] += (lp * 0.6 + sub * 0.5) * env * 0.42 * v
                        }

                    case .lead:
                        let f = freq(e.midi)
                        let noteLen = Float(e.duration)
                        let release: Float = 0.08
                        let len = min(total - start, Int((noteLen + release) * sr))
                        var phase: Float = 0
                        var lp: Float = 0
                        for i in 0..<len {
                            let t = Float(i) / sr
                            let vib = t > 0.15 ? sinf(twoPi * 5.5 * t) * 0.004 : 0
                            phase += f * (1 + vib) / sr
                            if phase >= 1 { phase -= 1 }
                            let square: Float = phase < 0.5 ? 1 : -1
                            let tri = 1 - 4 * abs(phase - 0.5)
                            lp += (square * 0.45 + tri * 0.7 - lp) * 0.25
                            var env: Float
                            if t < 0.006 { env = t / 0.006 }
                            else { env = 0.65 + 0.35 * expf(-(t - 0.006) * 9) }
                            if t > noteLen { env *= max(0, 1 - (t - noteLen) / release) }
                            lead[start + i] += lp * env * 0.2 * v
                        }

                    case .pad:
                        let f = freq(e.midi)
                        let noteLen = Float(e.duration)
                        let release: Float = 0.35
                        let len = min(total - start, Int((noteLen + release) * sr))
                        var p1: Float = 0, p2: Float = 0
                        var lp: Float = 0
                        for i in 0..<len {
                            let t = Float(i) / sr
                            p1 += f * 1.003 / sr; if p1 >= 1 { p1 -= 1 }
                            p2 += f * 0.997 / sr; if p2 >= 1 { p2 -= 1 }
                            let s = (p1 * 2 - 1) + (p2 * 2 - 1)
                            lp += (s - lp) * 0.025
                            var env = min(1, t / 0.25)
                            if t > noteLen { env *= max(0, 1 - (t - noteLen) / release) }
                            out[start + i] += lp * env * 0.045 * v
                        }

                    case .chime:
                        let f = freq(e.midi)
                        let len = min(total - start, Int(max(0.6, e.duration) * Double(sr)))
                        for i in 0..<len {
                            let t = Float(i) / sr
                            let s = sinf(twoPi * f * t) + 0.35 * sinf(twoPi * f * 2.01 * t) + 0.12 * sinf(twoPi * f * 3.98 * t)
                            out[start + i] += s * expf(-t * 3.2) * min(1, t / 0.003) * 0.18 * v
                        }
                    }
                }

                // Dotted-eighth echo on the lead for some space.
                let delay = Int((60.0 / song.level.bpm) * 0.75 * sampleRate)
                if delay > 0 && delay < total {
                    for i in delay..<total {
                        lead[i] += lead[i - delay] * 0.32
                    }
                }
                for i in 0..<total {
                    out[i] = tanhf((out[i] + lead[i]) * 0.95)
                }
                // Fade the very end.
                let fade = min(total, Int(0.8 * sr))
                for i in 0..<fade {
                    out[total - fade + i] *= 1 - Float(i) / Float(fade)
                }
            }
        }
        return mix
    }
}
