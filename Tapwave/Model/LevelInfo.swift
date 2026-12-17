import Foundation

enum ScaleKind: Hashable {
    case major, minor, dorian, lydian, phrygian, mixolydian

    var intervals: [Int] {
        switch self {
        case .major: return [0, 2, 4, 5, 7, 9, 11]
        case .minor: return [0, 2, 3, 5, 7, 8, 10]
        case .dorian: return [0, 2, 3, 5, 7, 9, 10]
        case .lydian: return [0, 2, 4, 6, 7, 9, 11]
        case .phrygian: return [0, 1, 3, 5, 7, 8, 10]
        case .mixolydian: return [0, 2, 4, 5, 7, 9, 10]
        }
    }
}

struct LevelInfo: Identifiable, Hashable {
    let id: Int
    let name: String
    let mood: String
    let bpm: Double
    let seed: UInt64
    let bars: Int
    let density: Double
    let chordChance: Double
    let scale: ScaleKind
    let root: Int

    var isDaily: Bool { id >= 1000 }

    var difficulty: Int {
        min(5, max(1, Int((density * 4 + (bpm - 85) / 25).rounded())))
    }

    static let campaign: [LevelInfo] = [
        LevelInfo(id: 0, name: "First Pulse", mood: "Warm-up", bpm: 88, seed: 11, bars: 22, density: 0.15, chordChance: 0, scale: .major, root: 60),
        LevelInfo(id: 1, name: "Night Drive", mood: "Chill synth", bpm: 96, seed: 2024, bars: 26, density: 0.3, chordChance: 0.2, scale: .dorian, root: 57),
        LevelInfo(id: 2, name: "Paper Lanterns", mood: "Floaty", bpm: 104, seed: 777, bars: 26, density: 0.4, chordChance: 0.3, scale: .lydian, root: 62),
        LevelInfo(id: 3, name: "Static Bloom", mood: "Glitchy", bpm: 112, seed: 4242, bars: 28, density: 0.5, chordChance: 0.4, scale: .minor, root: 58),
        LevelInfo(id: 4, name: "Glass Circuit", mood: "Bright", bpm: 120, seed: 9001, bars: 28, density: 0.6, chordChance: 0.5, scale: .mixolydian, root: 60),
        LevelInfo(id: 5, name: "Overclock", mood: "Driving", bpm: 128, seed: 31337, bars: 30, density: 0.7, chordChance: 0.6, scale: .phrygian, root: 56),
        LevelInfo(id: 6, name: "Solar Flare", mood: "Intense", bpm: 138, seed: 65535, bars: 34, density: 0.82, chordChance: 0.7, scale: .minor, root: 61),
        LevelInfo(id: 7, name: "Event Horizon", mood: "Final", bpm: 150, seed: 123_456_789, bars: 38, density: 0.92, chordChance: 0.85, scale: .dorian, root: 55),
    ]

    /// A fresh, seeded remix every day.
    static func daily(for date: Date = Date()) -> LevelInfo {
        let cal = Calendar(identifier: .gregorian)
        let c = cal.dateComponents([.year, .month, .day], from: date)
        let key = (c.year ?? 2026) * 10000 + (c.month ?? 1) * 100 + (c.day ?? 1)
        var rng = SeededRNG(seed: UInt64(key))
        let scales: [ScaleKind] = [.major, .minor, .dorian, .lydian, .phrygian, .mixolydian]
        let names = ["Neon", "Velvet", "Chrome", "Prism", "Echo", "Lunar", "Pixel", "Tidal", "Hyper", "Cinder"]
        let nouns = ["Rush", "Drift", "Cascade", "Spark", "Run", "Haze", "Loop", "Bloom", "Surge", "Waltz"]
        return LevelInfo(
            id: 1000 + (key % 100_000),
            name: "\(names.randomElement(using: &rng)!) \(nouns.randomElement(using: &rng)!)",
            mood: "Daily Remix",
            bpm: Double(Int.random(in: 100...140, using: &rng)),
            seed: UInt64(key) &* 2654435761,
            bars: 30,
            density: Double.random(in: 0.45...0.8, using: &rng),
            chordChance: 0.5,
            scale: scales.randomElement(using: &rng)!,
            root: Int.random(in: 55...63, using: &rng)
        )
    }
}
