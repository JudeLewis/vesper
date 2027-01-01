import SwiftUI
import VesperCore
import VesperUI

/// Home (SPEC.md 9.1): the mic, what's been dictated, and the newest words in the dictionary.
struct HomeView: View {
    let vesper: PhoneVesper
    let firstRun: FirstRunModel
    let openDictionary: () -> Void
    /// "Finish setting up", until the keyboard has worked (SPEC.md 9.5).
    @State private var setUpCard: FinishSettingUp?
    @Environment(\.scenePhase) private var scenePhase
    @State private var addingWord: WordRow?
    /// The Apple Intelligence card "Got it" last hid (SPEC.md 9.1).
    @AppStorage("aiNoticeHidden") private var aiNoticeHidden = ""
    @State private var showsDifference = false

    var body: some View {
        SkyPage(sky: 248) {
            HomeSky(vesper: vesper)
        } header: {
            hero
        } content: {
            VStack(spacing: 24) {
                Text(talkLine)
                    .font(.system(.body, design: .rounded, weight: .medium))
                    .foregroundStyle(Look.soft)
                    .padding(.top, 60)
                notices
                if !vesper.figures.isEmpty { Figures(figures: vesper.figures) }
                dictionary
                if !vesper.recent.items.isEmpty { RecentCard(texts: Array(vesper.recent.items.prefix(10)), copy: vesper.copy) }
            }
        }
        .wordForms(vesper.words, word: $addingWord, snippet: .constant(nil), fixing: .constant(false))
        // Back from Settings or another app: the keyboard may have been turned on meanwhile.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { setUpCard = firstRun.finishSettingUp() }
        }
    }

    // MARK: The sky

    private var hero: some View {
        VStack {
            HStack {
                Text(HomePage.greeting(hour: Calendar.current.component(.hour, from: .now)))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(HomePage.status(
                    problem: vesper.micProblem != nil || vesper.modelProblem != nil, gettingReady: !vesper.canTalk,
                    downloading: vesper.readyStage != .gettingReady))
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.18), in: .capsule)
                    .fixedSize()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .padding(.top, 14)
            Spacer()
        }
        .overlay(alignment: .bottom) { mic.offset(y: 53) }
    }

    private var mic: some View {
        Button { vesper.talk() } label: {
            ZStack {
                switch vesper.phase {
                case .idle: Image(systemName: "mic.fill")
                case .recording: Image(systemName: "stop.fill")
                case .transcribing: ProgressView().tint(Dusk.night)
                }
            }
            .font(.system(size: 34, weight: .medium))
            .foregroundStyle(Dusk.night)
            .contentTransition(.symbolEffect(.replace))
            .frame(width: 92, height: 92)
            .background(Look.sun, in: .circle)
            .padding(7)
            .background(Look.back, in: .circle)
            .shadow(color: Dusk.glow.opacity(0.35), radius: 22)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(vesper.phase == .transcribing)
        .sensoryFeedback(.impact, trigger: vesper.phase == .recording)
        .accessibilityLabel(vesper.phase == .idle ? "Talk" : talkLine)
    }

    private var talkLine: String {
        switch vesper.phase {
        case .idle: "Tap to talk"
        case .recording: "Listening. Tap to stop"
        case .transcribing: "Writing"
        }
    }

    // MARK: What's going on

    @ViewBuilder private var notices: some View {
        if let card = setUpCard {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Image(systemName: "keyboard.fill")
                            .font(.title3)
                            .foregroundStyle(Look.icon)
                            .frame(width: 40, height: 40)
                            .background(Look.disc, in: .rect(cornerRadius: 12))
                            .accessibilityHidden(true)
                        Text(card.title).font(.headline)
                    }
                    Text(card.line).foregroundStyle(Look.soft)
                }
                .row()
                link(card.button) { firstRun.carryOn() }
            }
        }
        if let card = vesper.waitCard, vesper.preparing != nil || card.step == .ready {
            GettingReady(card: card, retrying: vesper.downloadRetrying, megabytes: vesper.downloadMegabytes, hebrew: vesper.languages.hebrewOnly, fromKeyboard: vesper.openedFromKeyboard)
        } else if vesper.openedFromKeyboard, vesper.sessionOn {
            Card {
                Label("You\u{2019}re live. Tap \u{25C0} at the top left to jump back.", systemImage: "arrow.uturn.backward.circle.fill")
                    .font(.headline)
                    .foregroundStyle(Look.on)
                    .row()
            }
        }
        if let percent = vesper.hebrewPercent {
            Card { Text(HomePage.hebrewLine(percent: percent)).monospacedDigit().foregroundStyle(Look.soft).row() }
        }
        if let problem = vesper.micProblem ?? vesper.modelProblem {
            Card {
                Text(problem).row()
                if vesper.modelProblem != nil { link("Try again") { vesper.loadModel() } }
            }
        }
        aiNotice
        unsent
        if vesper.sessionOn, vesper.canTalk || vesper.preparing == nil {
            Card {
                Text(vesper.micReady.homeLine).row()
                link("Turn off") { vesper.endSession("turned off in the app") }
            }
        }
        if let question = vesper.editQuestion {
            // A spoken edit from Talk (SPEC.md 4.13): nothing changes without a yes.
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text(question.question).font(.headline)
                    Text(question.said).foregroundStyle(Look.soft).textSelection(.enabled)
                }
                .row()
                HStack {
                    Button("No, keep every word") { vesper.answerEdit(false) }
                    Spacer()
                    Button("Yes") { vesper.answerEdit(true) }.fontWeight(.bold)
                }
                .fontWeight(.semibold)
                .foregroundStyle(Look.on)
                .buttonStyle(.plain)
                .row()
            }
        }
        if vesper.lastText != nil || vesper.note != nil {
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    if let text = vesper.lastText { Text(text).textSelection(.enabled) }
                    if let note = vesper.note { Text(note).font(.subheadline).foregroundStyle(Look.soft) }
                }
                .row()
            }
        }
    }

    /// A dictation that didn't come through, kept to try again (SPEC.md 9.1).
    @ViewBuilder private var unsent: some View {
        if vesper.unsentAt != nil {
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Unsent.title).font(.headline)
                    Text(Unsent.line).foregroundStyle(Look.soft)
                }
                .row()
                HStack {
                    Button("Delete", role: .destructive) { vesper.forgetUnsent() }
                    Spacer()
                    if vesper.retrying {
                        ProgressView()
                    } else {
                        Button(Unsent.tryAgain) { vesper.retryUnsent() }
                            .fontWeight(.bold)
                            .disabled(!(vesper.canTalk || vesper.preparing == nil) || vesper.phase != .idle)
                    }
                }
                .fontWeight(.semibold)
                .foregroundStyle(Look.on)
                .buttonStyle(.plain)
                .row()
            }
        }
    }

    /// Why the writing isn't tidied by Apple Intelligence, and what to do about it (SPEC.md 9.1).
    @ViewBuilder private var aiNotice: some View {
        let state = vesper.aiState
        if AppleIntelligence.showsNotice(state, hidden: aiNoticeHidden), let notice = AppleIntelligence.notice(for: state) {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Image(systemName: notice.symbol)
                            .font(.title3)
                            .foregroundStyle(Look.icon)
                            .frame(width: 40, height: 40)
                            .background(Look.disc, in: .rect(cornerRadius: 12))
                            .accessibilityHidden(true)
                        Text(notice.title).font(.headline)
                    }
                    Text(notice.body).foregroundStyle(Look.soft)
                    if !notice.steps.isEmpty {
                        Text(notice.steps.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(Look.disc, in: .rect(cornerRadius: 14))
                    }
                }
                .row()
                if notice.canHide {
                    HStack {
                        if notice.explains { Button("What works without it") { showsDifference = true } }
                        Spacer()
                        Button("Got it") { aiNoticeHidden = state.rawValue }.fontWeight(.bold)
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Look.on)
                    .buttonStyle(.plain)
                    .row()
                }
            }
            .sheet(isPresented: $showsDifference) { AIDifferenceSheet() }
        }
    }

    private func link(_ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(name).fontWeight(.semibold).foregroundStyle(Look.on).row() }.buttonStyle(.plain)
    }

    // MARK: The dictionary

    private var dictionary: some View {
        VStack(spacing: 12) {
            HStack {
                Heading("Dictionary")
                Button(action: openDictionary) {
                    HStack(spacing: 5) {
                        Text("\(vesper.words.rows.count) \(vesper.words.rows.count == 1 ? "word" : "words")")
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Look.on)
                    .padding(.trailing, 8)
                    .contentShape(.rect)
                    .fixedSize()
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the dictionary")
            }
            // As many as fit.
            let newest = HomePage.newestWords(vesper.words.rows.map(\.written))
            ViewThatFits(in: .horizontal) {
                ForEach((0...newest.count).reversed(), id: \.self) { chips(Array(newest.prefix($0))) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func chips(_ words: [String]) -> some View {
        HStack(spacing: 8) {
            ForEach(words, id: \.self) { word in
                Text(word)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 15)
                    .frame(minHeight: 38)
                    .background(Look.card, in: .capsule)
            }
            Button { addingWord = WordRow() } label: {
                Label("Add", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Dusk.night)
                    .padding(.horizontal, 15)
                    .frame(minHeight: 38)
                    .background(Dusk.coral, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add a word")
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// Apart from the rest, as it's always moving.
private struct HomeSky: View {
    let vesper: PhoneVesper

    var body: some View {
        ZStack {
            Dusk.sunset
            // The sun, just below the edge.
            RadialGradient(colors: [Color(red: 1, green: 0.67, blue: 0.5).opacity(0.75), .clear], center: .bottom, startRadius: 20, endRadius: 230)
            MilkyWayView(sound: vesper.phase == .recording ? { vesper.sound } : nil, count: 320)
                .padding(.top, 60)
                .padding(.bottom, 40)
        }
        .clipShape(Hill())
        .accessibilityHidden(true)
    }

    /// Curved along the bottom, as the world is.
    private struct Hill: Shape {
        func path(in rect: CGRect) -> Path {
            let edge = rect.maxY - 34
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: edge))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: edge), control: CGPoint(x: rect.midX, y: rect.maxY + 34))
            path.closeSubpath()
            return path
        }
    }
}

/// How much has been dictated on this iPhone (SPEC.md 6.4).
private struct Figures: View {
    let figures: [Stats.Figure]

    var body: some View {
        // Side by side, or one under another if the letters are too big.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 8) { ForEach(figures) { tile($0).frame(maxWidth: .infinity) } }
            VStack(spacing: 10) { ForEach(figures) { tile($0) } }
        }
    }

    private func tile(_ figure: Stats.Figure) -> some View {
        VStack(spacing: 1) {
            Text(figure.value).font(.system(.title2, design: .rounded, weight: .bold).monospacedDigit())
            Text(figure.label).font(.footnote.weight(.medium)).foregroundStyle(Look.soft)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

private struct RecentCard: View {
    let texts: [String]
    let copy: (String) -> Void
    /// The one just copied, with a tick for a moment.
    @State private var copied: String?

    var body: some View {
        VStack(spacing: 12) {
            Heading("Recent")
            Card {
                ForEach(Array(texts.enumerated()), id: \.offset) { _, text in
                    Button {
                        copy(text)
                        copied = text
                    } label: {
                        HStack(spacing: 14) {
                            Text(text).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: copied == text ? "checkmark" : "doc.on.doc")
                                .foregroundStyle(copied == text ? Look.on : Look.soft)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .multilineTextAlignment(.leading)
                        .row()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(text)
                    .accessibilityHint("Copies it")
                }
            }
        }
        .sensoryFeedback(trigger: copied) { $1 == nil ? nil : .success }
        .task(id: copied) {
            guard copied != nil, (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            copied = nil
        }
    }
}

/// The card shown while the speech model downloads and tunes in (SPEC.md 9.1, 21 Dec 2026): one bar
/// for the whole wait that never stands still, the steps ticked off, the time left, and why.
private struct GettingReady: View {
    let card: ReadyWait.Card
    let retrying: Bool
    let megabytes: Int
    let hebrew: Bool
    let fromKeyboard: Bool

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    if card.step == .ready {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Look.on)
                    } else {
                        ProgressView()
                    }
                    Text(title).font(.headline)
                    Spacer()
                }
                Bar(fraction: card.fraction)
                Text(card.timeLeft)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Look.on)
                    .contentTransition(.numericText())
                HStack(spacing: 14) {
                    ForEach(Array(card.steps.enumerated()), id: \.offset) { _, step in
                        Label(step.name, systemImage: symbol(step.mark))
                            .font(.footnote.weight(step.mark == .now ? .semibold : .regular))
                            .foregroundStyle(step.mark == .toCome ? Look.soft : step.mark == .done ? Look.on : Look.ink)
                    }
                }
                Text(ReadyWait.why(card.step, retrying: retrying, megabytes: megabytes))
                    .font(.subheadline)
                    .foregroundStyle(Look.soft)
                if fromKeyboard {
                    Text("When it says Ready, tap \u{25C0} at the top left.")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Look.on)
                }
            }
            .row()
        }
        .animation(.easeInOut(duration: 0.3), value: card.step)
    }

    private var title: String {
        switch card.step {
        case .download: AppGettingReady.title(.downloading(percent: 0, retrying: retrying), hebrew: hebrew)
        case .tuneIn: AppGettingReady.title(.gettingReady)
        case .ready: "Ready"
        }
    }

    private func symbol(_ mark: ReadyWait.Mark) -> String {
        switch mark {
        case .done: "checkmark.circle.fill"
        case .now: "circle.dotted"
        case .toCome: "circle"
        }
    }
}

/// The card's bar. It glides to each new place over the second until the next, so it never stands still.
private struct Bar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { space in
            ZStack(alignment: .leading) {
                Capsule().fill(Look.line)
                Capsule().fill(Look.sun)
                    .frame(width: max(8, space.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: 8)
        .animation(.linear(duration: 1), value: fraction)
        .accessibilityElement()
        .accessibilityLabel("Getting ready")
        .accessibilityValue("\(Int(fraction * 100)) percent")
    }
}
