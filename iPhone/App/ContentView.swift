import VesperCore
import VesperUI
import SwiftUI
import UIKit

/// The Vesper app's one screen (SPEC.md 9.1).
struct ContentView: View {
    @Bindable var vesper: PhoneVesper
    let firstRun: FirstRunModel

    var body: some View {
        NavigationStack {
            List {
                if let since = vesper.preparingSince, vesper.preparing != nil {
                    Section { GettingReady(since: since, fromKeyboard: vesper.openedFromKeyboard) }
                } else if vesper.openedFromKeyboard && vesper.sessionOn {
                    Section {
                        Label("Vesper is on. Tap ◀ at the top left to go back.", systemImage: "arrow.uturn.backward.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.tint)
                    }
                }

                Section {
                    Text(statusLine)
                    if vesper.sessionOn {
                        Button("Turn off now") { vesper.endSession("turned off in the app") }
                    }
                    if vesper.modelProblem != nil {
                        Button("Try again") { vesper.loadModel() }
                    }
                }

                Section {
                    talkButton
                    if let note = vesper.note {
                        Text(note).foregroundStyle(.secondary)
                    }
                    if let text = vesper.lastText {
                        Text(text).textSelection(.enabled)
                    }
                }

                if !vesper.figures.isEmpty {
                    Section { StatsCard(figures: vesper.figures) }
                        .listRowBackground(Dusk(glowsAt: 1.6))
                }

                if !vesper.recent.items.isEmpty {
                    Section("Recent (tap to copy)") {
                        ForEach(Array(vesper.recent.items.prefix(10).enumerated()), id: \.offset) { _, text in
                            Button { vesper.copy(text) } label: {
                                Text(text).lineLimit(2).foregroundStyle(.primary)
                            }
                        }
                    }
                }

                Section("Settings") {
                    Toggle("Tidy speech (drops um and er)", isOn: $vesper.tidy)
                    Picker("English", selection: $vesper.british) {
                        Text("UK").tag(true)
                        Text("US").tag(false)
                    }
                    Toggle("Sounds", isOn: $vesper.sounds)
                    Toggle("Autocorrect (keyboard)", isOn: $vesper.autocorrect)
                    Toggle("AI tidy-up (Apple Intelligence)", isOn: $vesper.aiTidy)
                    Toggle("Type as I speak (keyboard; turns AI tidy-up off)", isOn: $vesper.typeAsISpeak)
                    Toggle("Fix \u{201C}no wait, I mean\u{201D} (Apple Intelligence)", isOn: $vesper.fixCorrections)
                    Toggle("Whisper mode (for speaking quietly)", isOn: $vesper.whisper)
                    #if KEYBOARD_MIC
                    Toggle("Listen in the keyboard, without opening Vesper (a test)", isOn: $vesper.earOn)
                    #endif
                    NavigationLink("Word list and snippets") {
                        WordsView(model: vesper.words)
                            .navigationTitle("Word list and snippets")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }

                Section("Setting up the keyboard") {
                    Button("Show me, step by step") { firstRun.start() }
                    Text("1. Tap Open Settings below.\n2. Tap Keyboards.\n3. Turn on Vesper, then Allow Full Access.\n4. In any app, tap 🌐 under the keyboard to switch to Vesper.")
                    Text("Full Access lets the keyboard and this app share a few small files. Vesper's keyboard sends nothing online.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            }
            .navigationTitle("Vesper")
        }
    }

    private var statusLine: String {
        if let problem = vesper.micProblem { return problem }
        if let problem = vesper.modelProblem { return problem }
        if vesper.preparing != nil { return AppGettingReady.statusLine }
        if vesper.sessionOn { return AppGettingReady.sessionOn }
        return "Ready"
    }

    private var talkButton: some View {
        Button { vesper.talk() } label: {
            HStack(spacing: 12) {
                switch vesper.phase {
                case .idle:
                    Image(systemName: "mic.fill")
                    Text("Talk")
                case .recording:
                    Image(systemName: "stop.fill")
                    Text("Listening. Tap to stop.")
                case .transcribing:
                    ProgressView().tint(.white)
                    Text("Writing")
                }
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(vesper.phase == .recording ? Color.red : Color.accentColor, in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(vesper.phase == .transcribing)
        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
    }
}

/// How much has been dictated on this iPhone (SPEC.md 6.4).
private struct StatsCard: View {
    let figures: [Stats.Figure]

    var body: some View {
        // Side by side, or one under another if the letters are too big.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 8) { ForEach(figures) { tile($0).frame(maxWidth: .infinity) } }
            VStack(alignment: .leading, spacing: 10) { ForEach(figures) { tile($0) } }
        }
        .foregroundStyle(.white)
        .padding(.vertical, 8)
    }

    private func tile(_ figure: Stats.Figure) -> some View {
        VStack(spacing: 2) {
            Text(figure.value).font(.title2.weight(.bold).monospacedDigit())
            Text(figure.label).font(.footnote)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// The card shown while the speech model gets ready for this iPhone, which takes
/// minutes the first time and after every update (SPEC.md 9.1).
private struct GettingReady: View {
    let since: Date
    let fromKeyboard: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ProgressView()
                Text("Getting Vesper ready").font(.headline)
                Spacer()
                TimelineView(.periodic(from: since, by: 1)) { context in
                    let seconds = max(0, Int(context.date.timeIntervalSince(since)))
                    Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            Text(AppGettingReady.explanation)
                .font(.subheadline)
            if fromKeyboard {
                Text("Once it says Ready, tap \u{25C0} at the top left to go back.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
            }
        }
        .padding(.vertical, 6)
    }
}
