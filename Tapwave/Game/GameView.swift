import SpriteKit
import SwiftUI

struct GameView: View {
    let level: LevelInfo
    var onNext: ((LevelInfo) -> Void)?

    @EnvironmentObject private var progress: ProgressStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("tw.skin") private var skinID = "neon"
    @AppStorage("tw.speed") private var speed = 5.0
    @AppStorage("tw.offsetMs") private var offsetMs = 0.0
    @AppStorage("tw.haptics") private var haptics = true

    private enum Phase: Equatable {
        case composing, playing, paused, finished(GameResult, newBest: Bool)
    }

    @State private var phase: Phase = .composing
    @State private var scene: GameScene?
    @State private var song: Song?
    @State private var player = SongPlayer()
    @State private var samplesReady = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Skin.with(id: skinID).gradient.ignoresSafeArea()

                if let scene {
                    SpriteView(scene: scene, isPaused: phase == .paused, preferredFramesPerSecond: 120, options: [.ignoresSiblingOrder])
                        .id(ObjectIdentifier(scene))
                        .ignoresSafeArea()
                }

                switch phase {
                case .composing:
                    ComposingView(level: level)
                case .playing:
                    hud
                case .paused:
                    pauseMenu
                case .finished(let result, let newBest):
                    ResultsView(level: level, result: result, newBest: newBest, nextLevel: nextLevel,
                                onRetry: { startRun(size: geo.size) },
                                onNext: { level in
                                    player.stop()
                                    onNext?(level)
                                },
                                onQuit: quit)
                }
            }
            .task { await compose(size: geo.size) }
        }
        .statusBarHidden()
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active && phase == .playing { pause() }
        }
        .onDisappear { player.stop() }
    }

    private var nextLevel: LevelInfo? {
        guard !level.isDaily, let i = LevelInfo.campaign.firstIndex(of: level),
              i + 1 < LevelInfo.campaign.count else { return nil }
        let next = LevelInfo.campaign[i + 1]
        return progress.isUnlocked(next) ? next : nil
    }

    private var hud: some View {
        VStack {
            HStack {
                Button(action: pause) {
                    Image(systemName: "pause.fill")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.12), in: Circle())
                }
                .padding(.leading, 14)
                Spacer()
            }
            .padding(.top, 6)
            Spacer()
        }
    }

    private var pauseMenu: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("Paused").font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text(level.name).foregroundStyle(.white.opacity(0.7))
                MenuButton(title: "Resume", systemImage: "play.fill", prominent: true) { resume() }
                MenuButton(title: "Restart", systemImage: "arrow.counterclockwise") {
                    if let size = scene?.size { startRun(size: size) }
                }
                MenuButton(title: "Quit", systemImage: "xmark") { quit() }
            }
            .padding(32)
        }
    }

    // MARK: Flow

    private func compose(size: CGSize) async {
        guard song == nil else { return }
        let lvl = level
        let start = Date()
        let built = await Task.detached(priority: .userInitiated) { () -> (Song, [Float]) in
            let s = SongGenerator.make(lvl)
            return (s, SongRenderer.render(s))
        }.value
        // Keep the composing card visible briefly so it doesn't flicker.
        let elapsed = Date().timeIntervalSince(start)
        if elapsed < 0.8 { try? await Task.sleep(nanoseconds: UInt64((0.8 - elapsed) * 1_000_000_000)) }
        song = built.0
        player.load(samples: built.1)
        startRun(size: size)
    }

    private func startRun(size: CGSize) {
        guard let song else { return }
        player.stop()
        let settings = GameSettings(approachTime: 2.2 - speed * 0.16,
                                    offset: offsetMs / 1000,
                                    haptics: haptics)
        let newScene = GameScene(size: size, song: song, skin: Skin.with(id: skinID), player: player, settings: settings)
        newScene.onFinish = { result in
            let best = progress.record(result, for: level)
            withAnimation(.spring(duration: 0.4)) { phase = .finished(result, newBest: best) }
        }
        scene = newScene
        phase = .playing
        player.start(leadIn: 0.6)
    }

    private func pause() {
        guard phase == .playing else { return }
        player.pause()
        scene?.isPaused = true
        phase = .paused
    }

    private func resume() {
        player.resume()
        scene?.isPaused = false
        phase = .playing
    }

    private func quit() {
        player.stop()
        dismiss()
    }
}

struct ComposingView: View {
    let level: LevelInfo
    @State private var animate = false

    var body: some View {
        VStack(spacing: 18) {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(0..<5) { i in
                    Capsule()
                        .fill(.white.opacity(0.85))
                        .frame(width: 8, height: animate ? CGFloat(14 + (i * 13) % 36) : 10)
                        .animation(.easeInOut(duration: 0.4).repeatForever().delay(Double(i) * 0.08), value: animate)
                }
            }
            .frame(height: 52)
            Text("Composing \u{201C}\(level.name)\u{201D}")
                .font(.headline).foregroundStyle(.white)
            Text("\(Int(level.bpm)) BPM \u{00B7} \(level.mood)")
                .font(.subheadline).foregroundStyle(.white.opacity(0.7))
        }
        .onAppear { animate = true }
    }
}

struct MenuButton: View {
    let title: String
    let systemImage: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .frame(maxWidth: 260)
                .padding(.vertical, 14)
                .foregroundStyle(prominent ? .black : .white)
                .background(prominent ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.14)),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
