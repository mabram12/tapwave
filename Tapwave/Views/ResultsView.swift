import SwiftUI

struct ResultsView: View {
    let level: LevelInfo
    let result: GameResult
    let newBest: Bool
    let nextLevel: LevelInfo?
    let onRetry: () -> Void
    let onNext: (LevelInfo) -> Void
    let onQuit: () -> Void

    @State private var shown = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Text(result.failed ? "Out of rhythm" : (result.fullCombo ? "Full Combo!" : "Cleared!"))
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text(level.name).foregroundStyle(.white.opacity(0.7))

                    Text(result.grade)
                        .font(.system(size: 96, weight: .black, design: .rounded))
                        .foregroundStyle(LinearGradient(colors: gradeColors, startPoint: .top, endPoint: .bottom))
                        .scaleEffect(shown ? 1 : 0.3)
                        .opacity(shown ? 1 : 0)

                    HStack(spacing: 8) {
                        ForEach(0..<3) { i in
                            Image(systemName: i < result.stars ? "star.fill" : "star")
                                .font(.title)
                                .foregroundStyle(i < result.stars ? .yellow : .white.opacity(0.3))
                                .scaleEffect(shown ? 1 : 0.1)
                                .animation(.spring(duration: 0.5, bounce: 0.5).delay(0.2 + Double(i) * 0.15), value: shown)
                        }
                    }

                    VStack(spacing: 4) {
                        Text(result.score.formatted())
                            .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                        if newBest && result.score > 0 {
                            Text("NEW BEST").font(.caption.weight(.heavy)).foregroundStyle(.yellow)
                        }
                    }

                    Grid(horizontalSpacing: 24, verticalSpacing: 8) {
                        stat("Accuracy", String(format: "%.1f%%", result.accuracy * 100))
                        stat("Max combo", "\(result.maxCombo)")
                        stat("Perfect", "\(result.perfect)")
                        stat("Great", "\(result.great)")
                        stat("Good", "\(result.good)")
                        stat("Miss", "\(result.miss)")
                    }
                    .padding()
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                    VStack(spacing: 12) {
                        if let nextLevel, !result.failed {
                            MenuButton(title: "Next: \(nextLevel.name)", systemImage: "forward.fill", prominent: true) {
                                onNext(nextLevel)
                            }
                        }
                        MenuButton(title: "Retry", systemImage: "arrow.counterclockwise",
                                   prominent: nextLevel == nil || result.failed, action: onRetry)
                        MenuButton(title: "Levels", systemImage: "list.bullet", action: onQuit)
                    }
                }
                .padding(28)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear { withAnimation(.spring(duration: 0.5, bounce: 0.4)) { shown = true } }
    }

    private var gradeColors: [Color] {
        switch result.grade {
        case "S+", "S": return [.yellow, .orange]
        case "A": return [.green, .mint]
        case "B": return [.cyan, .blue]
        case "C": return [.purple, .indigo]
        default: return [.gray, .red]
        }
    }

    private func stat(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(.white.opacity(0.7)).gridColumnAlignment(.leading)
            Text(value).foregroundStyle(.white).bold().monospacedDigit().gridColumnAlignment(.trailing)
        }
    }
}
