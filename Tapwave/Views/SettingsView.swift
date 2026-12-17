import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: SkinStore
    @EnvironmentObject private var progress: ProgressStore
    @Environment(\.dismiss) private var dismiss

    @AppStorage("tw.speed") private var speed = 5.0
    @AppStorage("tw.offsetMs") private var offsetMs = 0.0
    @AppStorage("tw.haptics") private var haptics = true
    @AppStorage("tw.devRevealed") private var devRevealed = false

    @State private var versionTaps = 0
    @State private var confirmReset = false

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        Text("Note speed: \(Int(speed))")
                        Slider(value: $speed, in: 1...10, step: 1)
                    }
                    VStack(alignment: .leading) {
                        Text("Audio offset: \(Int(offsetMs)) ms")
                        Slider(value: $offsetMs, in: -150...150, step: 5)
                        Text("If taps feel late, move this right. If they feel early, move it left. Bluetooth headphones usually need +100 ms or more.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Toggle("Haptics", isOn: $haptics)
                } header: { Text("Gameplay") }

                Section {
                    Button("Reset progress", role: .destructive) { confirmReset = true }
                }

                #if SIDELOAD_BUILD
                if devRevealed {
                    Section {
                        Toggle("Tester unlock (all skins)", isOn: $store.testerUnlock)
                    } header: { Text("Developer") } footer: {
                        Text("Only in sideloaded builds, since they can't make App Store purchases.")
                    }
                }
                #endif

                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(version).foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        versionTaps += 1
                        if versionTaps >= 7 && StoreKitBuildFlag.sideload { devRevealed = true }
                    }
                    Text("All music in Tapwave is composed on your device from a seed, so every level has its own original track.")
                        .font(.footnote).foregroundStyle(.secondary)
                } header: { Text("About") }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Reset all scores and stars?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive) { progress.reset() }
            }
        }
        .preferredColorScheme(.dark)
    }
}

enum StoreKitBuildFlag {
    static var sideload: Bool { SkinStore.isSideloadBuild }
}
