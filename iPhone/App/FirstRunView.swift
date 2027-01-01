import SwiftUI
import VesperCore

/// The first run (SPEC.md 9.5): one thing on each screen.
struct FirstRunView: View {
    @Bindable var run: FirstRunModel
    @FocusState private var isTyping: Bool

    private var vesper: PhoneVesper { run.vesper }

    var body: some View {
        VStack(spacing: 0) {
            top
            if run.step.hasTextBox {
                practice
            } else {
                page
                    .id(run.step)
                    .transition(.push(from: .trailing))
            }
            bottom
        }
        .foregroundStyle(.white)
        .background(Dusk().ignoresSafeArea())
        .preferredColorScheme(.dark)
        .animation(.snappy, value: run.step)
        .animation(.snappy, value: run.isDone)
        .task {
            while !Task.isCancelled {
                run.check()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onChange(of: run.step, initial: true) { _, step in focus(step) }
    }

    /// Keeps the keyboard up from one practice to the next.
    private func focus(_ step: FirstRunStep) {
        guard step.hasTextBox else { return isTyping = false }
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            isTyping = run.step.hasTextBox
        }
    }

    // MARK: The top

    private var top: some View {
        HStack(spacing: 14) {
            Button { run.goBack() } label: {
                Image(systemName: "chevron.left").font(.headline).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Back")
            .opacity(canGoBack ? 1 : 0)
            .disabled(!canGoBack)
            .accessibilityHidden(!canGoBack)
            ProgressView(value: run.step.progress)
                .tint(.white)
                .animation(.snappy, value: run.step)
                .accessibilityLabel("Progress")
            // Also balances the back button, so the line sits in the middle.
            Button { run.close() } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Close")
            .opacity(run.canClose ? 1 : 0)
            .disabled(!run.canClose)
            .accessibilityHidden(!run.canClose)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
    }

    private var canGoBack: Bool { FirstRun.back(from: run.step, run.facts) != nil }

    // MARK: The screens without a text box

    private var page: some View {
        ScrollView {
            VStack(spacing: 18) {
                if [.welcome, .gettingReady, .done].contains(run.step) {
                    MilkyWayView()
                        .frame(height: 260)
                        .padding(.top, 20)
                        // Out to the sides.
                        .padding(.horizontal, -28)
                } else {
                    Image(systemName: run.isDone ? "checkmark.circle.fill" : run.step == .microphone ? "mic.fill" : "keyboard.fill")
                        .font(.system(size: 64))
                        .contentTransition(.symbolEffect(.replace))
                        .frame(height: 150)
                        .padding(.top, 20)
                        .accessibilityHidden(!run.isDone)
                        .accessibilityLabel("Done")
                }
                Text(FirstRun.title(of: run.step, run.facts))
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                if run.step == .keyboard { keyboardSteps }
                withGlobe(line)
                    .font(run.step == .keyboard ? .subheadline : .title3)
                    .opacity(0.85)
                if run.step == .gettingReady { timer }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var line: String {
        if run.step == .gettingReady, let problem = vesper.modelProblem { return problem }
        return FirstRun.line(for: run.step, run.facts)
    }

    /// The globe as it looks on the keyboard, in place of the emoji.
    private func withGlobe(_ line: String) -> Text {
        let parts = line.components(separatedBy: "🌐")
        return parts.dropFirst().reduce(Text(parts[0])) { Text("\($0)\(Image(systemName: "globe"))\($1)") }
    }

    private var keyboardSteps: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(FirstRun.keyboardSteps.enumerated()), id: \.offset) { number, step in
                HStack(spacing: 14) {
                    Image(systemName: run.isDone ? "checkmark.circle.fill" : "\(number + 1).circle.fill")
                        .font(.title2)
                        .contentTransition(.symbolEffect(.replace))
                    Text(step).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.12), in: .rect(cornerRadius: 18))
    }

    @ViewBuilder private var timer: some View {
        if vesper.preparing != nil, vesper.modelProblem == nil, let card = vesper.waitCard, card.step == .download {
            // The download, with the time left (SPEC.md 9.1).
            Label("\(AppGettingReady.title(vesper.readyStage, hebrew: vesper.languages.hebrewOnly)): \(card.timeLeft)", systemImage: "arrow.down.circle")
                .font(.title3.monospacedDigit())
        } else if let since = vesper.preparingSince, vesper.modelProblem == nil {
            TimelineView(.periodic(from: since, by: 1)) { context in
                let seconds = max(0, Int(context.date.timeIntervalSince(since)))
                Label(String(format: "%d:%02d", seconds / 60, seconds % 60), systemImage: "hourglass")
                    .font(.title3.monospacedDigit())
            }
        }
    }

    // MARK: The screens with a text box

    private var practice: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(FirstRun.title(of: run.step, run.facts))
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                withGlobe(FirstRun.line(for: run.step, run.facts)).opacity(0.85)
                if let phrase = FirstRun.phrase(for: run.step) {
                    Text("\u{201C}\(phrase)\u{201D}")
                        .font(.headline)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white.opacity(0.12), in: .rect(cornerRadius: 16))
                }
                // One text box for them all, so the keyboard stays where it is.
                TextField(run.step == .switching ? "Tap here if the keyboard\u{2019}s hidden" : "Your words land here", text: $run.text, axis: .vertical)
                    .lineLimit(2...7)
                    .focused($isTyping)
                    .tint(.white)
                    .padding(14)
                    .background(.black.opacity(0.25), in: .rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(run.isDone ? 0.8 : 0.25)))
                if run.isDone {
                    Label("Nailed it", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .transition(.opacity)
                } else if run.step == .switching {
                    Button("Asked for Full Access? Turn it on in Settings") { run.openSettings() }
                        .font(.footnote)
                        .underline()
                        .buttonStyle(.plain)
                }
                if run.step == .whisper, run.isDone, vesper.whisperMode == .automatic {
                    Text("From now on, Vesper notices when you whisper.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                }
                if run.step.isPractice, let problem = vesper.micProblem ?? vesper.modelProblem { Text(problem).font(.footnote) }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .animation(nil, value: run.step)
    }

    // MARK: The bottom

    private var bottom: some View {
        VStack(spacing: 12) {
            if [.welcome, .microphone, .keyboard].contains(run.step), vesper.preparing != nil {
                HStack(spacing: 8) {
                    ProgressView().tint(.white)
                    Text(FirstRun.downloading)
                }
                .font(.footnote)
            }
            if run.step == .done, run.facts.keyboardOpened, vesper.sessionOn {
                Text(vesper.micReady.firstRunLine).font(.footnote)
            }
            if let button { big(button.label, action: button.action) }
            if run.step.hasNotNow, !run.isDone {
                Button("Not now") { run.goOn() }
                    .font(.subheadline.weight(.semibold))
                    .opacity(0.8)
                    .frame(minHeight: 32)
                    .buttonStyle(.plain)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .padding(.vertical, run.step.hasTextBox ? 10 : 16)
    }

    private var button: (label: String, action: () -> Void)? {
        switch run.step {
        case .welcome: return ("Let\u{2019}s go", { run.goOn() })
        case .microphone:
            if run.isDone { return nil }
            // "Continue", not "Allow": iOS asks the real question next, and Apple's review prefers it.
            return run.facts.microphone == .refused ? ("Open Settings", { run.openSettings() }) : ("Continue", { run.allowMicrophone() })
        case .keyboard: return run.isDone ? nil : ("Open Settings", { run.openSettings() })
        case .gettingReady: return vesper.modelProblem == nil ? nil : ("Try again", { vesper.loadModel() })
        case .switching: return nil
        case .message, .email, .whisper: return run.isDone ? ("Next", { run.goOn() }) : nil
        case .done: return (FirstRun.doneButton(run.facts), { run.goOn() })
        }
    }

    private func big(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.headline)
                .foregroundStyle(Dusk.night)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(.white, in: .capsule)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: 480)
    }
}
