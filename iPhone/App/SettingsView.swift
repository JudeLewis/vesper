import SwiftUI
import VesperCore

/// Settings, and how to set up the keyboard (SPEC.md 9.1 and 9.5).
struct SettingsView: View {
    @Bindable var vesper: PhoneVesper
    let firstRun: FirstRunModel

    var body: some View {
        SkyPage(sky: 104) {
            Sunset()
        } header: {
            SkyTitle(title: "Settings") {}
        } content: {
            VStack(spacing: 12) {
                Heading("How it writes")
                Card {
                    choice("Tidy speech", "Drops um and er", $vesper.tidy)
                    choice("AI tidy-up", "Punctuation and small slips, with Apple Intelligence", $vesper.aiTidy)
                    choice("Fix \u{201C}no wait, I mean\u{201D}", "Keeps only what you meant, with Apple Intelligence", $vesper.fixCorrections)
                    choice("Listen for your dictionary words", "Hears them by their sound. A 98 MB download", $vesper.listensForWords)
                    choice("Whisper mode", "For speaking quietly", $vesper.whisper)
                    HStack {
                        Text("English")
                        Spacer()
                        Picker("English", selection: $vesper.british) {
                            Text("UK").tag(true)
                            Text("US").tag(false)
                        }
                        .labelsHidden()
                        .tint(Look.soft)
                        .padding(.trailing, -12)
                    }
                    .padding(.vertical, -6)
                    .row()
                }
                Heading("Keyboard").padding(.top, 12)
                Card {
                    choice("Autocorrect", nil, $vesper.autocorrect)
                    choice("Type as I speak", "Words appear while you talk. Turns AI tidy-up off", $vesper.typeAsISpeak)
                    choice("Sounds", "As listening starts and stops", $vesper.sounds)
                    #if KEYBOARD_MIC
                    choice("Listen in the keyboard", "Without opening Vesper (a test)", $vesper.earOn)
                    #endif
                }
                Heading("Setting up the keyboard").padding(.top, 12)
                Card {
                    link("Show me, step by step") { firstRun.start() }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("1. Tap Open Settings below.\n2. Tap Keyboards.\n3. Turn on Vesper, then Allow Full Access.\n4. In any app, tap 🌐 under the keyboard to switch to Vesper.")
                        Text("Full Access lets the keyboard and this app share a few small files. Vesper\u{2019}s keyboard sends nothing online.")
                            .font(.footnote)
                            .foregroundStyle(Look.soft)
                    }
                    .row()
                    link("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            }
            .padding(.top, 22)
        }
    }

    private func choice(_ name: String, _ detail: String?, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                if let detail { Text(detail).font(.footnote).foregroundStyle(Look.soft) }
            }
        }
        .tint(Dusk.glow)
        .row()
    }

    private func link(_ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(name).fontWeight(.semibold).foregroundStyle(Look.on).row() }.buttonStyle(.plain)
    }
}
