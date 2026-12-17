import StoreKit
import SwiftUI

struct SkinShopView: View {
    @EnvironmentObject private var store: SkinStore
    @EnvironmentObject private var progress: ProgressStore
    @AppStorage("tw.skin") private var skinID = "neon"
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let bundle = store.product(for: StoreIDs.bundle), !store.owns(productID: StoreIDs.bundle) {
                        Button {
                            Task { await store.buy(StoreIDs.bundle) }
                        } label: {
                            HStack {
                                Image(systemName: "sparkles").font(.title2)
                                VStack(alignment: .leading) {
                                    Text("All Skins Bundle").font(.headline)
                                    Text("Every premium skin, now and future").font(.caption).opacity(0.8)
                                }
                                Spacer()
                                Text(bundle.displayPrice).font(.headline)
                            }
                            .foregroundStyle(.black)
                            .padding()
                            .background(LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing),
                                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        ForEach(Skin.all) { skin in
                            SkinCard(skin: skin,
                                     unlocked: store.isUnlocked(skin, stars: progress.totalStars),
                                     selected: skin.id == skinID,
                                     price: priceText(skin)) {
                                tap(skin)
                            }
                        }
                    }

                    Button("Restore Purchases") { Task { await store.restore() } }
                        .font(.footnote)
                        .padding(.top, 8)
                }
                .padding()
            }
            .background(Color(white: 0.07).ignoresSafeArea())
            .navigationTitle("Skins")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .alert(store.message ?? "", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
                Button("OK", role: .cancel) {}
            }
            .task { await store.load() }
        }
        .preferredColorScheme(.dark)
    }

    private func priceText(_ skin: Skin) -> String {
        switch skin.unlock {
        case .free: return "Free"
        case .stars(let n): return "\(n) \u{2605}"
        case .purchase(let id): return store.product(for: id)?.displayPrice ?? "Premium"
        }
    }

    private func tap(_ skin: Skin) {
        if store.isUnlocked(skin, stars: progress.totalStars) {
            skinID = skin.id
            return
        }
        switch skin.unlock {
        case .purchase(let id): Task { await store.buy(id) }
        case .stars(let n): store.message = "Earn \(n) stars in the campaign to unlock \(skin.name). You have \(progress.totalStars)."
        case .free: break
        }
    }
}

struct SkinCard: View {
    let skin: Skin
    let unlocked: Bool
    let selected: Bool
    let price: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack {
                    skin.gradient
                    HStack(spacing: 8) {
                        ForEach(0..<4) { lane in
                            notePreview(lane)
                                .offset(y: CGFloat([-14, 8, -4, 12][lane]))
                        }
                    }
                }
                .frame(height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(skin.name).font(.subheadline.bold()).foregroundStyle(.white)
                        Text(skin.tagline).font(.caption2).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                HStack {
                    if selected {
                        Label("Equipped", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else if unlocked {
                        Text("Equip").foregroundStyle(.white)
                    } else {
                        Label(price, systemImage: "lock.fill").foregroundStyle(.yellow)
                    }
                    Spacer()
                }
                .font(.caption.bold())
            }
            .padding(10)
            .background(.white.opacity(selected ? 0.16 : 0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(selected ? Color(skin.accentColor) : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func notePreview(_ lane: Int) -> some View {
        let color = skin.swiftUIColors[lane]
        switch skin.shape {
        case .pill: Capsule().fill(color).frame(width: 28, height: 12)
        case .circle: Circle().fill(color).frame(width: 20, height: 20)
        case .square: Rectangle().fill(color).frame(width: 22, height: 14)
        case .diamond: Rectangle().fill(color).frame(width: 14, height: 14).rotationEffect(.degrees(45))
        }
    }
}
