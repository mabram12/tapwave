import Foundation

/// Deterministic SplitMix64 so every level always composes the same song.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &self) < p }
}

enum Instrument {
    case kick, snare, hat, openHat, bass, lead, pad, chime
}

struct MusicEvent {
    var time: Double
    var duration: Double
    var instrument: Instrument
    var midi: Int
    var velocity: Float
}

struct ChartNote: Identifiable {
    let id: Int
    let time: Double
    let lane: Int
}

struct Song {
    let level: LevelInfo
    let events: [MusicEvent]
    let notes: [ChartNote]
    let pulses: [Double]
    let duration: Double
}

/// Composes an original piece of music for a level from its seed, and charts
/// the playable notes from the lead melody so taps always land on the music.
enum SongGenerator {
    private static let progressions: [[Int]] = [
        [0, 5, 3, 4], [0, 3, 4, 4], [5, 3, 0, 4], [0, 4, 5, 3],
        [0, 6, 5, 4], [0, 2, 3, 4], [3, 4, 0, 0], [0, 5, 1, 4],
    ]

    private struct MotifNote {
        let step: Int
        let length: Int
        let offset: Int
    }

    static func make(_ level: LevelInfo) -> Song {
        var rng = SeededRNG(seed: level.seed)
        let scale = level.scale.intervals
        let beat = 60.0 / level.bpm
        let stepLen = beat / 4
        let barLen = beat * 4
        let introBars = 2
        let outroBars = 2
        let totalBars = level.bars

        func midi(_ degree: Int, octave: Int) -> Int {
            let n = scale.count
            let d = ((degree % n) + n) % n
            let o = Int((Double(degree) / Double(n)).rounded(.down))
            return level.root + 12 * (octave + o) + scale[d]
        }

        let prog = progressions.randomElement(using: &rng)!
        let motifA = makeMotif(density: level.density, rng: &rng)
        let motifB = makeMotif(density: min(1, level.density + 0.15), rng: &rng)

        var events: [MusicEvent] = []
        var notes: [ChartNote] = []
        var pulses: [Double] = []

        func t(_ bar: Int, _ step: Int) -> Double { Double(bar) * barLen + Double(step) * stepLen }

        for bar in 0..<totalBars {
            let chord = prog[bar % prog.count]
            let isIntro = bar < introBars
            let isOutro = bar >= totalBars - outroBars
            let body = bar - introBars
            let sectionB = !isIntro && !isOutro && (body / 8) % 2 == 1
            let lastBarOfSection = !isIntro && (body % 8 == 7)

            // Pad: soft chord bed every bar.
            for tone in [0, 2, 4] {
                events.append(MusicEvent(time: t(bar, 0), duration: barLen, instrument: .pad,
                                         midi: midi(chord + tone, octave: 0), velocity: 1))
            }

            if isOutro {
                if bar == totalBars - outroBars {
                    events.append(MusicEvent(time: t(bar, 0), duration: 0.4, instrument: .kick, midi: 0, velocity: 1))
                    events.append(MusicEvent(time: t(bar, 0), duration: barLen * 2, instrument: .chime,
                                             midi: midi(0, octave: 1), velocity: 1))
                    events.append(MusicEvent(time: t(bar, 0), duration: barLen, instrument: .bass,
                                             midi: midi(0, octave: -2), velocity: 1))
                    notes.append(ChartNote(id: notes.count, time: t(bar, 0), lane: 1))
                    notes.append(ChartNote(id: notes.count, time: t(bar, 0), lane: 2))
                    pulses.append(t(bar, 0))
                }
                continue
            }

            // Hats.
            for step in 0..<16 {
                if isIntro {
                    if step % 4 == 2 { events.append(MusicEvent(time: t(bar, step), duration: 0.05, instrument: .hat, midi: 0, velocity: 0.8)) }
                    continue
                }
                if sectionB {
                    if step == 14 {
                        events.append(MusicEvent(time: t(bar, step), duration: 0.25, instrument: .openHat, midi: 0, velocity: 0.8))
                    } else {
                        events.append(MusicEvent(time: t(bar, step), duration: 0.05, instrument: .hat, midi: 0,
                                                 velocity: step % 2 == 0 ? 0.9 : 0.5))
                    }
                } else if step % 2 == 0 {
                    events.append(MusicEvent(time: t(bar, step), duration: 0.05, instrument: .hat, midi: 0,
                                             velocity: step % 4 == 0 ? 0.9 : 0.6))
                }
            }

            if isIntro {
                if bar == introBars - 1 {
                    // Count-in clicks.
                    for b in 0..<4 {
                        events.append(MusicEvent(time: t(bar, b * 4), duration: 0.5, instrument: .chime,
                                                 midi: midi(b == 3 ? 4 : 0, octave: 2), velocity: 0.35))
                        pulses.append(t(bar, b * 4))
                    }
                }
                continue
            }

            // Kick + bass.
            var kicks: [Int] = sectionB ? [0, 4, 8, 12] : [0, 8]
            if !sectionB {
                if rng.chance(0.5) { kicks.append(10) }
                if rng.chance(0.3) { kicks.append(6) }
            }
            for step in kicks.sorted() {
                events.append(MusicEvent(time: t(bar, step), duration: 0.35, instrument: .kick, midi: 0, velocity: 1))
                events.append(MusicEvent(time: t(bar, step), duration: stepLen * 2, instrument: .bass,
                                         midi: midi(chord, octave: -2), velocity: 1))
                pulses.append(t(bar, step))
            }
            if sectionB {
                for step in [2, 6, 10, 14] {
                    events.append(MusicEvent(time: t(bar, step), duration: stepLen * 1.5, instrument: .bass,
                                             midi: midi(chord, octave: -1), velocity: 0.7))
                }
            }

            // Snare (+ fill at section end).
            let snares = lastBarOfSection ? [4, 12, 13, 14, 15] : [4, 12]
            for step in snares {
                events.append(MusicEvent(time: t(bar, step), duration: 0.2, instrument: .snare, midi: 0,
                                         velocity: step > 12 ? 0.65 : 1))
            }

            // Lead melody from two-bar motif, transposed with the chord.
            let motif = sectionB ? motifB : motifA
            let half = bar % 2
            let offsets = motif.map(\.offset)
            let lo = offsets.min() ?? 0
            let hi = offsets.max() ?? 0
            for n in motif where n.step / 16 == half {
                let step = n.step % 16
                let time = t(bar, step)
                events.append(MusicEvent(time: time, duration: Double(n.length) * stepLen * 0.9, instrument: .lead,
                                         midi: midi(chord + n.offset, octave: 1), velocity: step % 4 == 0 ? 1 : 0.8))
                let span = max(1, hi - lo + 1)
                let lane = min(3, max(0, (n.offset - lo) * 4 / span))
                notes.append(ChartNote(id: notes.count, time: time, lane: lane))
                if step == 0 && sectionB && rng.chance(level.chordChance) {
                    notes.append(ChartNote(id: notes.count, time: time, lane: (lane + 2) % 4))
                    events.append(MusicEvent(time: time, duration: barLen, instrument: .chime,
                                             midi: midi(chord + 4, octave: 2), velocity: 0.5))
                }
            }
        }

        notes.sort { $0.time == $1.time ? $0.lane < $1.lane : $0.time < $1.time }
        let ordered = notes.enumerated().map { ChartNote(id: $0.offset, time: $0.element.time, lane: $0.element.lane) }

        return Song(level: level,
                    events: events,
                    notes: ordered,
                    pulses: pulses.sorted(),
                    duration: Double(totalBars) * barLen + 2.5)
    }

    private static func makeMotif(density: Double, rng: inout SeededRNG) -> [MotifNote] {
        var steps: [Int] = []
        var lastStep = -8
        let minGap = density > 0.75 ? 1 : 2
        for step in 0..<32 {
            let p: Double
            if step % 8 == 0 { p = 0.95 }
            else if step % 4 == 0 { p = 0.55 + density * 0.4 }
            else if step % 2 == 0 { p = density * 0.6 }
            else { p = density > 0.75 ? (density - 0.75) * 1.6 : 0 }
            if step - lastStep >= minGap && rng.chance(p) {
                steps.append(step)
                lastStep = step
            }
        }
        if steps.isEmpty { steps = [0, 8, 16, 24] }

        var notes: [MotifNote] = []
        var offset = [0, 2, 4].randomElement(using: &rng)!
        for (i, step) in steps.enumerated() {
            let next = i + 1 < steps.count ? steps[i + 1] : 32
            if i > 0 {
                let moves = [-2, -1, -1, 1, 1, 2, 3, -3, 0]
                offset += moves.randomElement(using: &rng)!
                offset = min(6, max(-2, offset))
            }
            // Land on chord tones on strong beats.
            if step % 8 == 0 {
                let tones = [0, 2, 4]
                offset = tones.min(by: { abs($0 - offset) < abs($1 - offset) })!
            }
            notes.append(MotifNote(step: step, length: min(4, next - step), offset: offset))
        }
        return notes
    }
}
