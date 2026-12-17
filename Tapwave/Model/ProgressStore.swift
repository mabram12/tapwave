import Foundation

struct GameResult: Equatable {
    var score: Int
    var maxCombo: Int
    var perfect: Int
    var great: Int
    var good: Int
    var miss: Int
    var failed: Bool

    var total: Int { perfect + great + good + miss }

    var accuracy: Double {
        guard total > 0 else { return 0 }
        return (Double(perfect) + Double(great) * 0.7 + Double(good) * 0.4) / Double(total)
    }

    var fullCombo: Bool { miss == 0 && !failed }

    var grade: String {
        if failed { return "F" }
        switch accuracy {
        case 0.95...: return fullCombo ? "S+" : "S"
        case 0.88...: return "A"
        case 0.78...: return "B"
        case 0.65...: return "C"
        default: return "D"
        }
    }

    var stars: Int {
        if failed { return 0 }
        if accuracy >= 0.93 { return 3 }
        if accuracy >= 0.8 { return 2 }
        return 1
    }
}

@MainActor
final class ProgressStore: ObservableObject {
    @Published private(set) var bestScores: [Int: Int] = [:]
    @Published private(set) var stars: [Int: Int] = [:]
    @Published private(set) var grades: [Int: String] = [:]

    private let defaults = UserDefaults.standard

    init() {
        bestScores = Self.load("tw.best")
        stars = Self.load("tw.stars")
        if let g = defaults.dictionary(forKey: "tw.grades") as? [String: String] {
            grades = Dictionary(uniqueKeysWithValues: g.compactMap { k, v in Int(k).map { ($0, v) } })
        }
    }

    private static func load(_ key: String) -> [Int: Int] {
        guard let d = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] else { return [:] }
        return Dictionary(uniqueKeysWithValues: d.compactMap { k, v in Int(k).map { ($0, v) } })
    }

    private func save() {
        defaults.set(Dictionary(uniqueKeysWithValues: bestScores.map { (String($0.key), $0.value) }), forKey: "tw.best")
        defaults.set(Dictionary(uniqueKeysWithValues: stars.map { (String($0.key), $0.value) }), forKey: "tw.stars")
        defaults.set(Dictionary(uniqueKeysWithValues: grades.map { (String($0.key), $0.value) }), forKey: "tw.grades")
    }

    /// Campaign stars only; daily remixes count for bragging rights.
    var totalStars: Int {
        stars.filter { $0.key < 1000 }.values.reduce(0, +)
    }

    func isUnlocked(_ level: LevelInfo) -> Bool {
        if level.isDaily || level.id == 0 { return true }
        return (stars[level.id - 1] ?? 0) > 0
    }

    /// Returns true when this was a new best score.
    @discardableResult
    func record(_ result: GameResult, for level: LevelInfo) -> Bool {
        var isBest = false
        if result.score > (bestScores[level.id] ?? 0) {
            bestScores[level.id] = result.score
            grades[level.id] = result.grade
            isBest = true
        }
        if result.stars > (stars[level.id] ?? 0) {
            stars[level.id] = result.stars
        }
        save()
        return isBest
    }

    func reset() {
        bestScores = [:]; stars = [:]; grades = [:]
        save()
    }
}
