import SwiftUI
import VesperCore

/// Settings, and how to set up the keyboard (SPEC.md 9.1 and 9.5).
struct SettingsView: View {
    @Bindable var vesper: PhoneVesper
    let firstRun: FirstRunModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        SkyPage(sky: 104) {
            Sunset()
        } header: {
            SkyTitle(title: "Settings") {}
        } content: {
            VStack(spacing: 12) {
                Heading("How it writes")
                Card {
                    englishChoice("Tidy speech", "Cuts the ums and ers", $vesper.tidy)
                    aiChoice("AI tidy-up", "Punctuation and small slips, fixed by Apple Intelligence", $vesper.aiTidy)
                    aiChoice("Fix \u{201C}no wait, I mean\u{201D}", "Keeps only what you meant, with Apple Intelligence", $vesper.fixCorrections)
                    englishChoice("Spoken edits, like \u{201C}delete that, start again\u{201D}", "Asks first, above the keys", $vesper.spokenEdits)
                    englishChoice("Listen for your dictionary words", "Gets your names right more often. A 98 MB download", $vesper.listensForWords)
                    choice("Keep recordings for testing", "For 7 days, then it turns itself off. On this iPhone only", $vesper.keepRecordings)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Whisper mode")
                            Text(vesper.whisperMode.phoneLine)
                                .font(.footnote)
                                .foregroundStyle(Look.soft)
                        }
                        Spacer()
                        Picker("Whisper mode", selection: $vesper.whisperMode) {
                            ForEach(WhisperMode.allCases, id: \.self) { Text($0.name).tag($0) }
                        }
                        .labelsHidden()
                        .tint(Look.soft)
                        .padding(.trailing, -12)
                    }
                    .padding(.vertical, -6)
                    .row()
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Language")
                            if !vesper.language.isEnglish {
                                Text(DictationLanguage.othersLine)
                                    .font(.footnote)
                                    .foregroundStyle(Look.soft)
                            }
                        }
                        Spacer()
                        Picker("Language", selection: languageChoice) {
                            Text(DictationLanguage.english.title(british: true)).tag(DictationLanguage.ukEnglish)
                            Text(DictationLanguage.english.title(british: false)).tag(DictationLanguage.usEnglish)
                            Section(DictationLanguage.othersLine) {
                                ForEach(DictationLanguage.others) { Text($0.name).tag($0.id) }
                            }
                        }
                        .labelsHidden()
                        .tint(Look.soft)
                        .padding(.trailing, -12)
                    }
                    .padding(.vertical, -6)
                    .row()
                }
                if let note = AppleIntelligence.settingsNote(for: vesper.aiState) {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(Look.soft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18)
                }
                Heading("Keyboard").padding(.top, 12)
                Card {
                    choice("Autocorrect", nil, $vesper.autocorrect)
                    choice("Feel the keys", "A light tap as you press each key", $vesper.keyTaps)
                    limited("Type as I speak", "Words appear as you talk. Turns AI tidy-up off", $vesper.typeAsISpeak,
                            why: vesper.language.typesAsYouSpeak ? nil : DictationLanguage.notInHebrew)
                    choice("Sounds", "A soft chime as it starts and stops", $vesper.sounds)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Keep the mic ready")
                            Text("So the keyboard doesn\u{2019}t bounce you to Vesper every time")
                                .font(.footnote)
                                .foregroundStyle(Look.soft)
                        }
                        Spacer()
                        Picker("Keep the mic ready", selection: $vesper.micReady) {
                            ForEach(MicReady.allCases, id: \.self) { Text($0.name).tag($0) }
                        }
                        .labelsHidden()
                        .tint(Look.soft)
                        .padding(.trailing, -12)
                    }
                    .padding(.vertical, -6)
                    .row()
                    #if KEYBOARD_MIC
                    choice("Listen in the keyboard", "Without opening Vesper (a test)", $vesper.earOn)
                    #endif
                }
                Heading("Set up the keyboard").padding(.top, 12)
                Card {
                    link("Walk me through it") { firstRun.start() }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("1. Tap Open Settings below.\n2. Tap Keyboards.\n3. Turn on Vesper, then Allow Full Access.\n4. In any app, hold 🌐 and pick Vesper.")
                        Text("Full Access only lets the keyboard talk to Vesper. It never sends anything online.")
                            .font(.footnote)
                            .foregroundStyle(Look.soft)
                    }
                    .row()
                    link("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
                Heading("Feedback").padding(.top, 12)
                Card {
                    Text("Ideas or problems? They go to the person who makes Vesper.").row()
                    link("Send feedback") { sendFeedback() }
                }
            }
            .padding(.top, 22)
        }
    }

    /// Vesper's feedback form in Safari, with nothing filled in (SPEC.md 10.3).
    private func sendFeedback() {
        if let page = Feedback.page() { openURL(page) }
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

    /// A switch that needs Apple Intelligence: off, greyed out and saying why when it can't
    /// be used (SPEC.md 9.1), or in another language than English (4.14). The choice itself is kept for when it can.
    private func aiChoice(_ name: String, _ detail: String, _ isOn: Binding<Bool>) -> some View {
        limited(name, detail, isOn, why: vesper.language.isEnglish ? AppleIntelligence.settingsLine(for: vesper.aiState) : DictationLanguage.englishOnly)
    }

    /// A switch that only works in English: off, greyed out and saying so in another language (SPEC.md 4.14).
    private func englishChoice(_ name: String, _ detail: String, _ isOn: Binding<Bool>) -> some View {
        limited(name, detail, isOn, why: vesper.language.isEnglish ? nil : DictationLanguage.englishOnly)
    }

    private func limited(_ name: String, _ detail: String, _ isOn: Binding<Bool>, why: String?) -> some View {
        choice(name, why ?? detail, Binding(get: { why == nil && isOn.wrappedValue }, set: { isOn.wrappedValue = $0 }))
            .disabled(why != nil)
    }

    /// One list for the language and, in English, UK or US (SPEC.md 4.1 and 4.14).
    private var languageChoice: Binding<String> {
        Binding(
            get: { DictationLanguage.choice(vesper.language, british: vesper.british) },
            set: { choice in
                let (language, british) = DictationLanguage.chosen(choice)
                if let british { vesper.british = british }
                vesper.language = language
            })
    }

    private func link(_ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(name).fontWeight(.semibold).foregroundStyle(Look.on).row() }.buttonStyle(.plain)
    }
}
