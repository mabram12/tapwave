import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var progress: ProgressStore
    @EnvironmentObject private var store: SkinStore
    @AppStorage("tw.skin") private var skinID = "neon"
    @State private var playing: LevelInfo?
    @State private var showSkins = false
    @State private var showSettings = false
    @State private var glow = false

    private var skin: Skin { Skin.with(id: skinID) }

    var body: some View {
        ZStack {
            skin.gradient.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    header
                    dailyCard
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Levels").font(.title3.bold()).foregroundStyle(.white)
                            Spacer()
                            Label("\(progress.totalStars)", systemImage: "star.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(.yellow)
                        }
                        ForEach(LevelInfo.campaign) { level in
                            LevelRow(level: level, skin: skin) { playing = level }
                        }
                    }
                }
                .padding(20)
            }
        }
        .fullScreenCover(item: $playing) { level in
            GameView(level: level) { next in
                playing = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { playing = next }
            }
            .environmentObject(progress)
            .environmentObject(store)
        }
        .sheet(isPresented: $showSkins) {
            SkinShopView().environmentObject(progress).environmentObject(store)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(progress).environmentObject(store)
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            HStack {
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape.fill").font(.title3)
                }
                Spacer()
                Button { showSkins = true } label: {
                    Label("Skins", systemImage: "paintpalette.fill").font(.subheadline.bold())
                }
            }
            .foregroundStyle(.white.opacity(0.85))

            HStack(spacing: 4) {
                ForEach(Array("TAPWAVE").indices, id: \.self) { i in
                    Text(String(Array("TAPWAVE")[i]))
                        .font(.system(size: 46, weight: .black, design: .rounded))
                        .foregroundStyle(skin.swiftUIColors[i % 4])
                        .offset(y: glow ? -4 : 4)
                        .animation(.easeInOut(duration: 0.9).repeatForever().delay(Double(i) * 0.09), value: glow)
                }
            }
            .shadow(color: Color(skin.accentColor).opacity(0.7), radius: 14)
            .padding(.top, 8)
            Text("Tap the lanes. Ride the wave.")
                .font(.subheadline).foregroundStyle(.white.opacity(0.7))
        }
        .onAppear { glow = true }
    }

    private var dailyCard: some View {
        let daily = LevelInfo.daily()
        return Button { playing = daily } label: {
            HStack(spacing: 14) {
                Image(systemName: "calendar.badge.clock")
                    .font(.title)
                    .foregroundStyle(.black)
                    .frame(width: 56, height: 56)
                    .background(Color(skin.accentColor), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text("DAILY REMIX").font(.caption.weight(.heavy)).foregroundStyle(Color(skin.accentColor))
                    Text(daily.name).font(.headline).foregroundStyle(.white)
                    Text("A new song every day \u{00B7} \(Int(daily.bpm)) BPM")
                        .font(.caption).foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                if let best = progress.bestScores[daily.id] {
                    Text(best.formatted()).font(.caption.bold().monospacedDigit()).foregroundStyle(.white)
                }
                Image(systemName: "play.fill").foregroundStyle(.white)
            }
            .padding(14)
            .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct LevelRow: View {
    let level: LevelInfo
    let skin: Skin
    let onPlay: () -> Void
    @EnvironmentObject private var progress: ProgressStore

    var body: some View {
        let unlocked = progress.isUnlocked(level)
        let stars = progress.stars[level.id] ?? 0
        Button(action: onPlay) {
            HStack(spacing: 14) {
                Text("\(level.id + 1)")
                    .font(.title2.weight(.black))
                    .foregroundStyle(unlocked ? .white : .white.opacity(0.3))
                    .frame(width: 44, height: 44)
                    .background(skin.swiftUIColors[level.id % 4].opacity(unlocked ? 0.45 : 0.1), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(level.name).font(.headline).foregroundStyle(.white)
                    HStack(spacing: 6) {
                        Text("\(Int(level.bpm)) BPM")
                        Text("\u{00B7}")
                        Text(level.mood)
                        Text("\u{00B7}")
                        HStack(spacing: 1) {
                            ForEach(0..<5) { i in
                                Image(systemName: "circle.fill").font(.system(size: 5))
                                    .opacity(i < level.difficulty ? 1 : 0.25)
                            }
                        }
                    }
                    .font(.caption).foregroundStyle(.white.opacity(0.65))
                }
                Spacer()
                if unlocked {
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 2) {
                            ForEach(0..<3) { i in
                                Image(systemName: i < stars ? "star.fill" : "star")
                                    .font(.caption2)
                                    .foregroundStyle(i < stars ? .yellow : .white.opacity(0.3))
                            }
                        }
                        if let grade = progress.grades[level.id] {
                            Text(grade).font(.caption.weight(.heavy)).foregroundStyle(.white)
                        }
                    }
                } else {
                    Image(systemName: "lock.fill").foregroundStyle(.white.opacity(0.4))
                }
            }
            .padding(12)
            .background(.white.opacity(unlocked ? 0.08 : 0.03), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
    }
}
