import VesperCore
import SwiftUI
import UIKit

/// The Vesper keyboard (SPEC.md 9.2 to 9.4). It can't use the microphone, so
/// it asks the Vesper app to listen and types what comes back.
final class KeyboardViewController: UIInputViewController {
    private lazy var talker = KeyboardTalker(keyboard: self)
    private var height: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: KeyboardView(talker: talker))
        host.view.backgroundColor = .clear
        // A second finger can press a key before the first lifts, as in fast typing.
        host.view.isMultipleTouchEnabled = true
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        let height = view.heightAnchor.constraint(equalToConstant: Self.height(width: view.bounds.width))
        height.priority = .defaultHigh + 1
        self.height = height
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            height,
        ])
        host.didMove(toParent: self)
    }

    /// As tall as the iPhone's own keyboard.
    private static func height(width: CGFloat) -> CGFloat { KeyboardLayout.barHeight(width: width) + KeyboardLayout.height(width: width) }

    /// It's on its side, or back upright.
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let needed = Self.height(width: view.bounds.width)
        if view.bounds.width > 0, height?.constant != needed { height?.constant = needed }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Vesper has its own mic, so iOS leaves out the one it draws below the keyboard and
        // only one shows. Without Full Access Vesper's can't listen, so iOS's stays.
        hasDictationKey = hasFullAccess
        matchTextBox()
        talker.appeared()
    }

    /// Some apps ask for a dark keyboard even by day.
    private func matchTextBox() {
        let style: UIUserInterfaceStyle = textDocumentProxy.keyboardAppearance == .dark ? .dark : .unspecified
        if overrideUserInterfaceStyle != style { overrideUserInterfaceStyle = style }
    }

    /// The text before the cursor may only be known once the keyboard is on screen.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        talker.textChanged()
        keysReactAtOnce()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        keysReactAtOnce()
    }

    /// iOS holds back touches near the screen's edges, watching for its own swipes, which
    /// made q, a, p and l slow to respond. Keys should react at once.
    private func keysReactAtOnce() {
        for recognizer in view.window?.gestureRecognizers ?? [] where recognizer.delaysTouchesBegan {
            recognizer.delaysTouchesBegan = false
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        talker.disappeared()
    }

    /// The text or the cursor moved (another text box, a tap in the text): the capital may change.
    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        matchTextBox()
        talker.textChanged()
    }

    override func selectionDidChange(_ textInput: (any UITextInput)?) {
        super.selectionDidChange(textInput)
        talker.textChanged()
    }

    /// Keyboards aren't allowed to open apps, but the app object is still in
    /// the responder chain and still answers this message. Wispr Flow's
    /// keyboard relies on the same thing.
    func openVesper() -> Bool {
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication,
               let method = class_getInstanceMethod(type(of: application), selector) {
                typealias Open = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
                let open = unsafeBitCast(method_getImplementation(method), to: Open.self)
                open(application, selector, KeyboardLink.startURL as NSURL, NSDictionary(), nil)
                return true
            }
            responder = current.next
        }
        return false
    }
}

/// Keeps the keyboard in step with the app, and turns taps into requests.
@MainActor
@Observable
final class KeyboardTalker {
    private(set) var state = KeyboardState.needsApp
    /// What the app is doing: the same, unless the keyboard is listening by itself (SPEC.md 9.8).
    private(set) var appState = KeyboardState.needsApp
    private(set) var note: String?
    /// The last few words said (SPEC.md 9.2).
    private(set) var heard: String?
    /// How dictations are written (SPEC.md 4.7): kept between uses.
    private(set) var tone = Tone.polished
    /// What holding the mic shows, in place of the keys.
    private(set) var showsMore = false

    /// Which page of keys (SPEC.md 9.2). Letters each time it opens.
    private(set) var page = KeyboardPage.letters
    /// The letters page's shift key and automatic capitals. Never keeps what was typed.
    private(set) var keys = LetterKeys()
    private(set) var returnKey = UIReturnKeyType.default
    private(set) var british = true
    /// A key has been pressed since the keyboard came up, so the bar is for suggestions.
    private(set) var hasTyped = false
    private(set) var suggestions: [Suggestion] = []
    /// The cursor is still straight after a dictation, so the bar shows undo.
    private(set) var canUndo = false
    /// Text is selected, and Command Mode could change it (SPEC.md 9.7).
    private(set) var canCommandSelection = false
    /// A word put right (SPEC.md 4.2): learnt already, or one to ask about.
    struct Offer {
        let entry: WordEntry
        let isLearnt: Bool
    }
    private(set) var offer: Offer?
    /// A spoken edit waiting for Yes or No (SPEC.md 4.13): nothing is typed until it's answered.
    private(set) var question: EditQuestion?
    /// One learnt as the keyboard closed, to show when it's next open.
    @ObservationIgnored private static var unseen: Offer?

    @ObservationIgnored private weak var keyboard: KeyboardViewController?
    @ObservationIgnored private var status: PhoneStatus?
    @ObservationIgnored private var wait = KeyboardWait()
    @ObservationIgnored private var lastTyped = LastTyped()
    /// Type as I speak (SPEC.md 9.4): what's been typed for the recording being made, and the
    /// text before the cursor when Talk was tapped.
    @ObservationIgnored private var live = KeyboardLive()
    @ObservationIgnored private var liveBefore: String?
    /// The recording this keyboard started, the only one it types live; nil once it's closed.
    @ObservationIgnored private var liveRecording: Int?
    @ObservationIgnored private var liveStoppedNoted = 0
    /// What was selected when ✨ was tapped, so Undo can put it back.
    @ObservationIgnored private var commandSelection: String?
    @ObservationIgnored private let tapFeel = UIImpactFeedbackGenerator(style: .light)
    /// As the finished words land.
    @ObservationIgnored private let landedFeel = UIImpactFeedbackGenerator(style: .soft)
    /// What the keyboard has shown since it came up: nothing yet, so no sound for what it finds.
    @ObservationIgnored private var shown: KeyboardState?
    @ObservationIgnored private var poll: Timer?
    @ObservationIgnored private var repeatDelete: Timer?
    /// Space is down: held long enough, it moves the cursor.
    @ObservationIgnored private var holdTimer: Timer?
    /// The text either side of the cursor while held space moves it, moved along with it.
    @ObservationIgnored private var cursorText: CursorText?
    @ObservationIgnored private var noteTimer: Timer?
    /// Watches for a dictated word being put right. iOS makes a new one of these each time the
    /// keyboard opens, and what's come up already shouldn't again.
    @ObservationIgnored private var dictionary = DictionaryOffer(offered: KeyboardTalker.offered)
    @ObservationIgnored private static var offered: Set<String> = []
    @ObservationIgnored private var lookTimer: Timer?
    @ObservationIgnored private var offerTimer: Timer?
    /// Words that someone has said no to.
    @ObservationIgnored private var never: [String] = []
    @ObservationIgnored private var soundFile: SoundFile?
    /// A word autocorrect changed that was changed back: offered once it's finished.
    @ObservationIgnored private var keptWord: String?
    /// The keys as drawn, told straight away which are pressed.
    @ObservationIgnored weak var keysView: KeysView?
    /// The fingers on the keys.
    @ObservationIgnored private var touches = KeyTouches() { didSet { showTouches() } }
    /// The word being typed, for autocorrect and suggestions: in memory only.
    @ObservationIgnored private var typing = KeyTyping()
    /// The word list, once it's read. Until then the keys are plain ones.
    @ObservationIgnored private var autocorrect: Autocorrect?
    @ObservationIgnored private var nextWords: NextWords?
    @ObservationIgnored private var wordsAfter: WordsAfter?
    /// Words that may be contractions without their apostrophe ("ill", I'll).
    @ObservationIgnored private var twins: Twins?
    @ObservationIgnored private var places: LetterPlaces?
    @ObservationIgnored private var placedLayout: KeyboardLayout?
    @ObservationIgnored private var settings: KeyboardSettings?
    /// Where this person's fingers land (SPEC.md 9.2), kept in the keyboard's own settings: only numbers.
    @ObservationIgnored private var habit: TouchHabit = UserDefaults.standard.data(forKey: "touchHabit")
        .flatMap { try? JSONDecoder().decode(TouchHabit.self, from: $0) } ?? TouchHabit()
    /// Names from Contacts and text replacements, as iOS gives them to keyboards: in memory only.
    @ObservationIgnored private var names: [String: String] = [:]
    @ObservationIgnored private let spelling = Spelling()
    @ObservationIgnored private var observer: NSObjectProtocol?
    /// The screen stays on while listening or writing (SPEC.md 9.4), only with the keyboard on screen.
    @ObservationIgnored private let screen: ScreenKeeper
    @ObservationIgnored private var onScreen = false
    #if KEYBOARD_MIC
    @ObservationIgnored private let ear = KeyboardEarModel()
    #endif

    init(keyboard: KeyboardViewController) {
        self.keyboard = keyboard
        screen = ScreenKeeper(keyboard: keyboard)
        #if KEYBOARD_MIC
        ear.trace = { [weak self] in self?.trace($0) }
        ear.changed = { [weak self] in self?.refresh() }
        ear.heardWords = { [weak self] in self?.heard = $0 }
        ear.failed = { [weak self] in self?.show($0) }
        ear.wrote = { [weak self] in self?.typeOwn($0) }
        #endif
    }

    var showsGlobe: Bool { keyboard?.needsInputModeSwitchKey ?? false }
    /// The speech model is loading in the keyboard, for minutes the first time (SPEC.md 9.8).
    var earIsGettingReady: Bool {
        #if KEYBOARD_MIC
        ear.phase == .gettingReady
        #else
        false
        #endif
    }
    /// Waiting for the app to finish getting the model ready (SPEC.md 9.8).
    var earWaitsForApp: Bool {
        #if KEYBOARD_MIC
        ear.waitsForApp
        #else
        false
        #endif
    }
    /// ✨ for Command Mode (SPEC.md 9.7).
    var showsCommand: Bool { KeyboardLink.showsCommand(in: appState, ai: aiOn) }
    private var aiOn = false
    /// The recording being made or written is a Command Mode instruction.
    private(set) var isCommand = false
    /// The Whisper button (SPEC.md 3.4): filled in while Whisper's on, until the mic goes off, and
    /// "Heard you whisper" under it for 2 seconds when Automatic turned it on.
    private(set) var whisperOn = false
    private(set) var heardWhisper = false
    @ObservationIgnored private var whisperButton = WhisperButton()
    @ObservationIgnored private var heardTimer: Timer?

    func appeared() {
        onScreen = true
        shown = nil
        page = keyboard?.textDocumentProxy.keyboardType == .numbersAndPunctuation ? .numbers : .letters
        showsMore = false
        hasTyped = false
        tapFeel.prepare()
        if keyboard?.hasFullAccess == true, let store = Shared.store { tone = store.tone() }
        updateShift()
        prepareTyping()
        watchAgain()
        Bell.listen(for: Bell.toKeyboard)
        if observer == nil {
            observer = NotificationCenter.default.addObserver(forName: Bell.toKeyboard, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
        // Also check every second, to notice when iOS has closed the app.
        poll?.invalidate()
        poll = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        // For the app's first run (SPEC.md 9.5), which looks every second. No ring: a newly started
        // app would take the last request for a new one.
        if keyboard?.hasFullAccess == true { Shared.store?.saveKeyboardOpened(at: .now) }
        #if KEYBOARD_MIC
        if let keyboard { ear.appeared(in: keyboard.view, fullAccess: keyboard.hasFullAccess) }
        #endif
        refresh()
        if let unseen = Self.unseen {
            Self.unseen = nil
            show(unseen)
        }
    }

    func disappeared() {
        #if KEYBOARD_MIC
        ear.disappeared()
        #endif
        poll?.invalidate()
        poll = nil
        letGoOfKeys()
        typing = KeyTyping()
        // One last look at what was put right. Nothing that was typed is kept once it's closed.
        let seen = offer?.entry
        lookForOffer(finished: true)
        dictionary.forget()
        if let offer, offer.isLearnt, offer.entry != seen { Self.unseen = offer }
        clearOffer()
        keptWord = nil
        // A question left unanswered goes: both ways are in Recent in Vesper (SPEC.md 4.13).
        if question != nil { trace("spoken edit: keyboard closed before an answer") }
        question = nil
        onScreen = false
        if let change = screen.keepOn(false) { trace(change) }
        // Text finishing after the keyboard has gone isn't typed anywhere (SPEC.md 9.4).
        wait.keyboardClosed()
        liveRecording = nil
    }

    func refresh() {
        let fullAccess = keyboard?.hasFullAccess ?? false
        status = fullAccess ? Shared.store?.status() : nil
        // Only set when changed, so the keyboard isn't redrawn every second for nothing.
        let newAppState = KeyboardLink.state(of: status, now: .now, fullAccess: fullAccess)
        if appState != newAppState { appState = newAppState }
        #if KEYBOARD_MIC
        if onScreen { ear.follow(appState) }
        let newState = KeyboardEar.state(app: appState, ear: ear.phase)
        #else
        let newState = appState
        #endif
        if state != newState { state = newState }
        if onScreen { showedState() }
        if aiOn != (status?.ai ?? false) { aiOn.toggle() }
        // Not while the keyboard is listening by itself: that's the app's last word, not this one.
        let newCommand = state == appState && status?.command ?? false
        if isCommand != newCommand { isCommand = newCommand }
        updateWhisper()
        if Listening.screen(in: state) == nil {
            if heard != nil { heard = nil }
        } else if state == appState, heard != status?.heard {
            heard = status?.heard
        }
        if let change = screen.keepOn(ScreenAwake.inKeyboard(state, onScreen: onScreen) || (earIsGettingReady && onScreen)) { trace(change) }

        typeLive()

        let delivery = wait.deliver(status?.result)
        if delivery != .nothing { typing.forget() }
        defer {
            if delivery != .nothing { updateShift() }
            updateSuggestions()
        }
        switch delivery {
        case .type(let text, let pressEnter) where status?.result.map({ live.typedSome(of: $0.id) }) == true:
            // Part of it is typed already: make what's typed match the finished text.
            let proxy = keyboard?.textDocumentProxy
            let target = Tidy.spaceInFront(of: text, after: liveBefore) + Tidy.forInsertion(text, pressEnter: pressEnter)
            if let id = status?.result?.id, let edit = live.show(target, recording: id, before: proxy?.documentContextBeforeInput, final: true) {
                apply(edit)
            }
            if live.stopped {
                show("The cursor moved, so Vesper stopped. It's all in Recent in Vesper")
                trace("live typing stopped part way")
            } else {
                if pressEnter { proxy?.insertText("\n") }
                landedFeel.impactOccurred()
                lastTyped.typed(pressEnter ? "" : target)
                watch(pressEnter ? nil : target)
                trace("typed \(text.count) characters as you spoke\(pressEnter ? ", then Return" : "")")
            }
        case .type where status?.result?.typedLive == true && status?.result?.id != liveRecording:
            // Another keyboard (before it was closed) typed part of it already: typing it all
            // here would double that part.
            show("Some of it typed as you spoke. All of it's in Recent in Vesper")
            trace("finished text not typed: another keyboard typed part of it")
        case .type(let text, let pressEnter):
            type(dictation: text, pressEnter: pressEnter)
        case .ask(let asked):
            question = asked
            landedFeel.impactOccurred()
            // Nothing is typed until it's answered, so VoiceOver says the question.
            UIAccessibility.post(notification: .announcement, argument: asked.question)
            trace("asked about a spoken edit")
        case .replace(let text):
            // Only over the text that was selected: if the cursor moved meanwhile,
            // the answer would land in the wrong place.
            guard let proxy = keyboard?.textDocumentProxy, proxy.selectedText == commandSelection else {
                show("The selection changed, so nothing was swapped. The answer's in Recent")
                trace("answer not typed: the selection changed")
                break
            }
            proxy.insertText(text)
            landedFeel.impactOccurred()
            lastTyped.typed(text, replacing: commandSelection)
            watch(nil)
            trace("typed \(text.count) characters over the selection")
        case .note(let message):
            show(message)
        case .nothing:
            break
        }
    }

    /// The sound as listening starts and stops (SPEC.md 9.2).
    private func showedState() {
        guard shown != state else { return }
        if Listening.screen(in: state) != nil {
            letGoOfKeys()
            showsMore = false
            clearOffer()
            landedFeel.prepare()
        }
        if let sound = Listening.sound(from: shown, to: state), status?.sounds == true { Sounds.play(sound) }
        shown = state
    }

    private func type(dictation text: String, pressEnter: Bool) {
        let proxy = keyboard?.textDocumentProxy
        let typed = Tidy.forInsertion(text, after: proxy?.documentContextBeforeInput, pressEnter: pressEnter)
        proxy?.insertText(typed)
        landedFeel.impactOccurred()
        if pressEnter {
            proxy?.insertText("\n")
            lastTyped.typed("")
            watch(nil)
        } else {
            lastTyped.typed(typed)
            watch(typed)
        }
        trace("typed \(text.count) characters\(pressEnter ? ", then Return" : "")")
    }

    /// Yes or No in the bar (SPEC.md 4.13): the change, or every word as said. The app has every
    /// word in Recent already; a yes adds the change there, and "again" then types it.
    func answerEdit(_ yes: Bool) {
        guard let question else { return }
        self.question = nil
        feelTap()
        let (text, pressEnter) = question.answer(yes)
        if yes {
            Shared.store?.saveLast(text)
            if !text.isEmpty { Shared.store?.addWritten(text) }
        }
        typing.forget()
        if text.isEmpty && !pressEnter {
            show(EditQuestion.deleted)
        } else {
            type(dictation: text, pressEnter: pressEnter)
        }
        updateShift()
        updateSuggestions()
        trace("spoken edit: \(yes ? "yes" : "no")")
    }

    /// A waiting question, answered No: anything else tapped means every word as said.
    private func settleQuestion() {
        if question != nil { answerEdit(false) }
    }

    #if KEYBOARD_MIC
    /// A dictation the keyboard heard and wrote by itself (SPEC.md 9.8).
    private func typeOwn(_ dictation: Dictation) {
        guard !dictation.text.isEmpty || dictation.pressEnter else { return show("Didn't catch that. Try again?") }
        typing.forget()
        type(dictation: dictation.text, pressEnter: dictation.pressEnter)
        updateShift()
        updateSuggestions()
    }
    #endif

    func talk() {
        showsMore = false
        settleQuestion()
        refresh()
        #if KEYBOARD_MIC
        if KeyboardEar.takesTap(app: appState, ear: ear.phase) {
            tapFeel.impactOccurred()
            if ear.phase == .listening {
                ear.finish()
            } else {
                ear.start(tone: tone, before: keyboard?.textDocumentProxy.documentContextBeforeInput.map { String($0.suffix(300)) })
            }
            return
        }
        #endif
        switch KeyboardLink.tap(in: state) {
        case .openApp:
            trace("opening the app")
            if keyboard?.openVesper() != true { show("Open Vesper to switch on the mic") }
        case .send(let kind):
            tapFeel.impactOccurred()
            // The text before the cursor goes with a start (SPEC.md 4.12), for the capital and names.
            let before = kind == .start ? keyboard?.textDocumentProxy.documentContextBeforeInput : nil
            let request = KeyboardRequest(id: KeyboardRequest.newID(), kind: kind, tone: tone, before: before)
            if kind == .start {
                liveBefore = before
                liveRecording = request.id
            }
            send(request)
        case .nothing:
            break
        }
    }

    /// ✨: listen for an instruction about the selected text (SPEC.md 9.7).
    func command() {
        showsMore = false
        settleQuestion()
        refresh()
        guard showsCommand else { return }
        tapFeel.impactOccurred()
        let selected = keyboard?.textDocumentProxy.selectedText
        let selection = selected?.isEmpty == false ? selected : nil
        commandSelection = selection
        send(KeyboardRequest(id: KeyboardRequest.newID(), kind: .command, tone: tone, selection: selection))
    }

    /// "again": the last dictation, typed again where the cursor is now (SPEC.md 9.4).
    func typeAgain() {
        tapFeel.impactOccurred()
        showsMore = false
        // With a question waiting, "again" is a no: every word as said, typed once.
        if question != nil { return answerEdit(false) }
        guard keyboard?.hasFullAccess == true else {
            show("Turn on Full Access to talk. Open Vesper to see how")
            return
        }
        guard let text = Shared.store?.last(), !text.isEmpty, let proxy = keyboard?.textDocumentProxy else {
            show("No dictation yet")
            return
        }
        let typed = Tidy.forInsertion(text, after: proxy.documentContextBeforeInput)
        typing.forget()
        proxy.insertText(typed)
        lastTyped.typed(typed)
        watch(typed)
        updateShift()
        updateSuggestions()
        trace("typed the last dictation again")
    }

    func cancel() {
        tapFeel.impactOccurred()
        #if KEYBOARD_MIC
        if ear.phase == .listening { return ear.cancel() }
        #endif
        send(KeyboardRequest(id: KeyboardRequest.newID(), kind: .cancel))
    }

    /// The Whisper button tapped: on or off until the mic goes off (SPEC.md 3.4).
    func tapWhisper() {
        tapFeel.impactOccurred()
        heardWhisper = false
        #if KEYBOARD_MIC
        // The keyboard's own listening (SPEC.md 9.8).
        if state != appState { return ear.chooseWhisper(!whisperOn) }
        #endif
        whisperOn = whisperButton.tap(app: status?.whisper == true)
        send(KeyboardRequest(id: KeyboardRequest.newID(), kind: whisperOn ? .whisperOn : .whisperOff))
    }

    /// As the app (or the keyboard's own listening) says; and when Automatic has just turned it
    /// on, "Heard you whisper" with a light tap you feel.
    private func updateWhisper() {
        var (on, heardAt) = (status?.whisper == true, status?.whisperHeard)
        #if KEYBOARD_MIC
        if state != appState { (on, heardAt) = (ear.whisperOn, ear.whisperHeard) }
        #endif
        let listening = state == .listening
        whisperButton.app(says: on, listening: listening)
        if whisperOn != whisperButton.isOn(app: on) { whisperOn.toggle() }
        if !listening, heardWhisper { heardWhisper = false }
        guard listening, onScreen, whisperButton.showsHeard(heardAt, now: .now) else { return }
        tapFeel.impactOccurred()
        heardWhisper = true
        heardTimer?.invalidate()
        heardTimer = Timer.scheduledTimer(withTimeInterval: WhisperButton.heardFor, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.heardWhisper = false }
        }
    }

    /// The "turn mic off" button: ends the session, so the orange dot goes.
    func turnMicOff() {
        tapFeel.impactOccurred()
        showsMore = false
        send(KeyboardRequest(id: KeyboardRequest.newID(), kind: .turnOff))
        show("Mic off. Tap it to start again")
    }

    /// Takes the last dictation back out, if the cursor is still straight after it.
    func undo() {
        tapFeel.impactOccurred()
        // Undo with a question waiting: nothing of it was typed, so it's dropped, not answered.
        if question != nil {
            question = nil
            show(EditQuestion.notTyped)
            trace("spoken edit: dropped by undo")
            return
        }
        guard let proxy = keyboard?.textDocumentProxy, let undo = lastTyped.undo(before: proxy.documentContextBeforeInput) else {
            show("Nothing to undo")
            return
        }
        typing.forget()
        for _ in 0..<undo.delete { proxy.deleteBackward() }
        if !undo.retype.isEmpty { proxy.insertText(undo.retype) }
        watch(nil)
        updateShift()
        updateSuggestions()
        trace(undo.retype.isEmpty ? "undid a dictation" : "undid a command, selected text put back")
    }

    /// The voice, for the bars: the keyboard's own, or what the app hears.
    func sound() -> SoundTail? {
        #if KEYBOARD_MIC
        if ear.phase == .listening { return ear.sound }
        #endif
        if soundFile == nil { soundFile = Shared.store.flatMap { SoundFile(in: $0.folder, writing: false) } }
        return soundFile?.read()
    }

    /// Type as I speak (SPEC.md 9.4): the words so far, typed and corrected as the app hears more.
    private func typeLive() {
        // Only the keyboard that started this recording, while it's open (SPEC.md 9.4).
        guard let words = status?.live, words.id == liveRecording, !words.text.isEmpty, let proxy = keyboard?.textDocumentProxy else { return }
        let target = Tidy.spaceInFront(of: words.text, after: liveBefore) + words.text
        if let edit = live.show(target, recording: words.id, before: proxy.documentContextBeforeInput) {
            typing.forget()
            apply(edit)
        } else if live.stopped, liveStoppedNoted != words.id {
            liveStoppedNoted = words.id
            trace("live typing stopped: the cursor moved")
        }
    }

    private func apply(_ edit: LiveEdit, keys: LetterKeys? = nil) {
        guard let proxy = keyboard?.textDocumentProxy else { return }
        for _ in 0..<edit.delete { proxy.deleteBackward() }
        if !edit.type.isEmpty { proxy.insertText(edit.type) }
        if let keys { setKeys(keys) }
        updateShift()
    }

    private func send(_ request: KeyboardRequest) {
        wait.sent(request, recording: status?.recording)
        Shared.store?.save(request)
        Bell.ring(Bell.toApp)
        trace("sent \(request.kind.rawValue)")
    }

    // MARK: Fingers on the keys (SPEC.md 9.2)

    func placed(_ layout: KeyboardLayout) {
        if layout != placedLayout, layout.key(.letter("q")) != nil {
            placedLayout = layout
            places = LetterPlaces(layout)
        }
    }

    func touchBegan(_ id: Int, at landed: CGPoint, time: TimeInterval, on layout: KeyboardLayout) {
        // While held space moves the cursor the keys are blank, and type nothing, as on Apple's.
        guard !touches.movesCursor else { return }
        perform(touches.finishOthers(at: time))
        // Only where it can go on learning: with autocorrect's help.
        let point = places.flatMap { help == nil ? nil : habit.aim(landed, on: layout, places: $0) } ?? landed
        guard var kind = layout.key(at: point)?.kind else { return }
        var swipeFrom: CGFloat?
        if case .letter(let under) = kind, let autocorrect, let places, !plainText {
            swipeFrom = layout.keyWidth * (typing.isMidWord ? KeyTouches.swipeMidWord : KeyTouches.swipe)
            let chances = typing.nextLetter(before: keyboard?.textDocumentProxy.documentContextBeforeInput, words: autocorrect.words, wordsAfter: wordsAfter)
            kind = .letter(SmartKeys.letter(at: point, under: under, places: places, chances: chances))
        }
        perform(touches.began(id, on: kind, at: landed, aimed: point, time: time, swipeFrom: swipeFrom))
        if kind == .space { waitForHold(id) }
    }

    /// A finger that stays put sends no moves, so space being held is checked for when the time is up.
    private func waitForHold(_ id: Int) {
        holdTimer?.invalidate()
        holdTimer = Timer.scheduledTimer(withTimeInterval: KeyTouches.hold, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.holdTimer = nil
                // The same clock as a touch's time.
                let effects = self.touches.held(id, time: ProcessInfo.processInfo.systemUptime)
                self.perform(effects)
            }
        }
    }

    func touchMoved(_ id: Int, through points: [SwipePoint], on layout: KeyboardLayout) {
        // All at once, so they're drawn once.
        var next = touches
        var effects: [KeyTouches.Effect] = []
        for point in points { effects += next.moved(id, to: point.place, time: point.time, on: layout) }
        touches = next
        perform(effects)
    }

    func isSwiping(_ id: Int) -> Bool { touches.isSwiping(id) }
    func touchEnded(_ id: Int, at time: TimeInterval) { perform(touches.ended(id, at: time)) }
    func forgetLost(_ on: Set<Int>) { perform(touches.forgetLost(on)) }
    func touchCancelled(_ id: Int) { perform(touches.cancelled(id)) }

    func letGoOfKeys() {
        let moving = touches.movesCursor
        touches = KeyTouches()
        holdTimer?.invalidate()
        holdTimer = nil
        stopDeleting()
        if moving { textChanged() }
    }

    private func showTouches() {
        keysView?.show(pressed: touches.pressed, raised: touches.raised, trail: touches.trail, blank: touches.movesCursor)
    }

    private func perform(_ effects: [KeyTouches.Effect]) {
        for effect in effects {
            // Another key while a spoken edit waits is a no, as on the Mac: every word said is
            // typed first. A delete only answers, so it can't take a letter of what was said.
            // Other keys answer in act, which VoiceOver uses too.
            if question != nil {
                switch effect {
                case .act(.delete, _, _):
                    answerEdit(false)
                    continue
                case .swipe:
                    answerEdit(false)
                default:
                    break
                }
            }
            switch effect {
            case .pressed: feelKey()
            case .act(.delete, _, _): startDeleting()
            case .act(let kind, let point, let landed): act(kind, at: point, landed: landed)
            case .swipe(let points): typeSwipe(points)
            case .stopDeleting: stopDeleting()
            case .startCursor:
                cursorText = nil
                feelTap()
            case .moveCursor(let across, let down): moveCursor(across: across, down: down)
            case .endCursor:
                cursorText = nil
                textChanged()
            }
        }
    }

    /// Space held and moved (SPEC.md 9.2): the cursor goes with the finger.
    private func moveCursor(across: Int, down: Int) {
        guard let proxy = keyboard?.textDocumentProxy else { return }
        // Read once, then moved along with the cursor, as iOS can be a move or two behind.
        var text = cursorText.flatMap { $0.runsOut(across: across, down: down) ? nil : $0 }
            ?? CursorText(before: proxy.documentContextBeforeInput, after: proxy.documentContextAfterInput)
        let offset = text.move(across: across, down: down, lineLength: CursorMoves.lineLength(width: keysView?.bounds.width ?? 393))
        // Selected text is in neither side, and the first move ends the selection: read it all again next time.
        cursorText = hasSelection ? nil : text
        guard offset != 0 else { return }
        proxy.adjustTextPosition(byCharacterOffset: offset)
        // The word being typed is behind the cursor now, and autocorrect's undo with it.
        typing.forget()
    }

    /// What a key does. VoiceOver presses keys this way too. `landed` is where the finger
    /// really landed, if it was moved for where this person's fingers land.
    func act(_ kind: KeyKind, at point: CGPoint?, landed: CGPoint? = nil) {
        if question != nil, EditQuestion.answersNo(kind) {
            answerEdit(false)
            if kind == .delete { return }
        }
        if !hasTyped { hasTyped = true }
        // The first delete would take the selected text, not the word before it.
        if hasSelection { typing.forget() }
        switch kind {
        case .letter(let letter): typeLetter(letter, at: point, landed: landed)
        case .character(let mark): type(mark)
        case .space: type(" ")
        case .newLine: type("\n")
        case .delete: delete()
        case .shift: tapShift()
        case .globe: keyboard?.advanceToNextInputMode()
        case .page(let page): self.page = page
        }
    }

    /// A letter from the letters page, a capital if shift is on.
    private func typeLetter(_ letter: String, at point: CGPoint?, landed: CGPoint?) {
        var next = keys
        apply(typing.letter(next.type(letter), at: point, landed: landed), keys: next)
        updateSuggestions()
        typed(finishing: false)
    }

    /// A word swiped across the letters (SPEC.md 9.2).
    private func typeSwipe(_ points: [SwipePoint]) {
        guard let autocorrect, let places else { return }
        let words = Swipe(points, places: places).map { autocorrect.words(for: $0) } ?? []
        // Nothing it could spell: the letter it landed on, rather than nothing (17 Dec 2026).
        guard !words.isEmpty else {
            if let first = points.first, case .letter(let letter)? = placedLayout?.key(at: first.place)?.kind { act(.letter(letter), at: first.place) }
            return
        }
        if hasSelection { typing.forget() }
        var next = keys
        let proxy = keyboard?.textDocumentProxy
        let found = next.type(words: words, before: proxy?.documentContextBeforeInput, capitals: capitals)
        apply(typing.swipe(found, before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput, at: .now, help: help), keys: next)
        learnTouches()
        if !hasTyped { hasTyped = true }
        updateSuggestions()
        typed(finishing: true)
    }

    /// Space, return, a number or a mark, after correcting the word it ends.
    private func type(_ mark: String) {
        let proxy = keyboard?.textDocumentProxy
        apply(typing.mark(mark, before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput, at: .now, help: help))
        learnTouches()
        // Back to the letters, as on Apple's keyboard.
        if page != .letters, mark == " " || mark == "'" { page = .letters }
        updateSuggestions()
        typed(finishing: true)
    }

    /// An emoji from the emoji page, which stays open for more.
    func type(emoji: String) {
        settleQuestion()
        feelKey()
        hasTyped = true
        typing.forget()
        keyboard?.textDocumentProxy.insertText(emoji)
        updateShift()
        updateSuggestions()
        typed(finishing: true)
    }

    private var hasSelection: Bool { keyboard?.textDocumentProxy.selectedText?.isEmpty == false }

    private func delete() {
        if hasSelection { typing.forget() }
        apply(typing.delete(before: keyboard?.textDocumentProxy.documentContextBeforeInput))
        if let word = typing.takeKept() { keptWord = word }
        updateSuggestions()
        // Partway through putting a word right.
        lookTimer?.invalidate()
        seeChange()
    }

    /// The emoji page's own keys.
    func pressDelete() {
        feelKey()
        if question != nil { return answerEdit(false) }
        startDeleting()
    }

    func releaseDelete() { stopDeleting() }

    func show(_ page: KeyboardPage) {
        feelKey()
        self.page = page
    }

    func pick(_ suggestion: Suggestion) {
        settleQuestion()
        feelKey()
        let proxy = keyboard?.textDocumentProxy
        apply(typing.pick(suggestion, before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput, help: help))
        if let word = typing.takeKept() { keptWord = word }
        hasTyped = true
        updateSuggestions()
        typed(finishing: true)
    }

    private func tapShift() {
        var next = keys
        next.tapShift(at: .now)
        setKeys(next)
    }

    // MARK: Autocorrect and suggestions (SPEC.md 9.2)

    /// Reads the word list once, away from the keys, and asks for what changes between uses:
    /// the app's choices, and the names and text replacements iOS gives keyboards.
    private func prepareTyping() {
        settings = keyboard?.hasFullAccess == true ? Shared.store?.keyboardSettings() : nil
        never = keyboard?.hasFullAccess == true ? Shared.store?.neverLearnt() ?? [] : []
        // Words added here that the app hasn't seen yet.
        if settings != nil { settings?.words += Shared.store?.addedWords().map(\.written) ?? [] }
        useSettings()
        if autocorrect == nil, let file = Bundle.main.url(forResource: "words", withExtension: "txt") {
            let pairsFile = Bundle.main.url(forResource: "pairs", withExtension: "txt")
            let twinsFile = Bundle.main.url(forResource: "twins", withExtension: "txt")
            Task { [weak self] in
                let (words, pairs, twins) = await Task.detached(priority: .userInitiated) {
                    ((try? Data(contentsOf: file)).map(TypingWords.init), pairsFile.flatMap { try? Data(contentsOf: $0) }.map(WordPairs.init),
                     twinsFile.flatMap { try? Data(contentsOf: $0) }.map(Twins.init))
                }.value
                guard let self, let words, self.autocorrect == nil else { return }
                self.twins = twins
                self.autocorrect = Autocorrect(words: words, pairs: pairs)
                self.useSettings()
                self.updateSuggestions()
                // Its first answer is slow: better now than in the middle of a word.
                try? await Task.sleep(for: .milliseconds(400))
                self.spelling.warmUp()
            }
        }
        if nextWords == nil, let file = Bundle.main.url(forResource: "next-words", withExtension: "txt") {
            // Read from where it lies, a little at a time.
            nextWords = (try? Data(contentsOf: file, options: .alwaysMapped)).map(NextWords.init)
        }
        if wordsAfter == nil, let file = Bundle.main.url(forResource: "words-after", withExtension: "txt") {
            // The same: about 2 MB, of which only the lines looked up are ever read.
            wordsAfter = (try? Data(contentsOf: file, options: .alwaysMapped)).map(WordsAfter.init)
        }
        // It may answer on another thread.
        keyboard?.requestSupplementaryLexicon { @Sendable [weak self] lexicon in
            Task { @MainActor in self?.learn(lexicon) }
        }
    }

    private func learn(_ lexicon: UILexicon) {
        names = [:]
        for entry in lexicon.entries where !entry.userInput.contains(" ") && !entry.documentText.isEmpty {
            names[entry.userInput.lowercased()] = entry.documentText
        }
        autocorrect?.names = names
    }

    private func useSettings() {
        british = settings?.british ?? English.britishByDefault(region: Locale.current.region?.identifier)
        spelling.british = british
        autocorrect?.british = british
        autocorrect?.setOwn(settings?.words ?? [])
        autocorrect?.names = names
    }

    /// Email and web addresses aren't words.
    private var plainText: Bool {
        guard let proxy = keyboard?.textDocumentProxy else { return true }
        if proxy.keyboardType == .emailAddress || proxy.keyboardType == .URL { return true }
        let kinds: [UITextContentType] = [.username, .emailAddress, .URL, .password, .newPassword, .oneTimeCode]
        return kinds.contains { proxy.textContentType == $0 }
    }

    /// What to correct with, or nil where nothing should be corrected or offered.
    private var help: KeyTyping.Help? {
        guard let autocorrect, let places, settings?.autocorrect != false, !plainText,
              keyboard?.textDocumentProxy.autocorrectionType != .no else { return nil }
        return KeyTyping.Help(autocorrect: autocorrect, places: places, isReal: { [spelling] in spelling.isReal($0) }, nextWords: nextWords, wordsAfter: wordsAfter, twins: twins, capitals: capitals)
    }

    /// The words above the keys: ways to finish the word being typed, or the next one.
    private func updateSuggestions() {
        let proxy = keyboard?.textDocumentProxy
        let selected = hasSelection
        let next = selected ? [] : typing.suggestions(before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput, help: help)
        if next != suggestions { suggestions = next }
        let command = selected && showsCommand
        if command != canCommandSelection { canCommandSelection = command }
    }

    /// The text or the cursor changed, by a key or by something else.
    func textChanged() {
        let proxy = keyboard?.textDocumentProxy
        typing.textChanged(before: proxy?.documentContextBeforeInput)
        let wanted = proxy?.returnKeyType ?? .default
        if wanted != returnKey { returnKey = wanted }
        updateShift()
        updateSuggestions()
        seeChange()
    }

    /// The keyboard was away for a moment, perhaps for another one to put a word right with.
    private func watchAgain() {
        guard onScreen, !dictionary.isWatching, keyboard?.hasFullAccess == true, let store = Shared.store,
              let date = store.lastWritten(), date.timeIntervalSinceNow > -DictionaryOffer.watched, let text = store.last() else { return }
        dictionary.watchAgain(text, from: date, at: .now)
    }

    // MARK: Holding the mic, and tones (SPEC.md 4.7)

    func toggleMore() {
        feelTap()
        showsMore.toggle()
    }

    func pick(_ tone: Tone) {
        feelTap()
        self.tone = tone
        if showsMore { showsMore = false }
        #if KEYBOARD_MIC
        ear.tone = tone
        #endif
        Shared.store?.save(tone)
        trace("tone \(tone.rawValue)")
    }

    // MARK: Learning words (SPEC.md 4.2)

    /// Vesper typed this, or something that can't be put right (nil).
    private func watch(_ text: String?) {
        guard keyboard?.hasFullAccess == true, let text else { return dictionary.forget() }
        dictionary.dictated(text, at: .now)
    }

    /// A key was pressed. `finishing` is for the ones that end a word.
    private func typed(finishing: Bool) {
        seeChange()
        guard finishing else { return }
        if let word = keptWord {
            keptWord = nil
            let before = keyboard?.textDocumentProxy.documentContextBeforeInput ?? ""
            if before.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).hasSuffix(word), names[word.lowercased()] == nil,
               let known, let entry = dictionary.kept(word, known) { show(Offer(entry: entry, isLearnt: false)) }
        }
        lookForOffer(finished: true)
    }

    /// Looks at what a dictation has become: now if the message has been sent, or after a pause, or
    /// a longer one at a word that may be half typed.
    private func seeChange() {
        let proxy = keyboard?.textDocumentProxy
        if dictionary.changed(before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput, at: .now) { return lookForOffer(finished: true) }
        guard dictionary.isWatching, repeatDelete == nil else { return }
        look(after: 2, finished: false)
    }

    private func look(after seconds: TimeInterval, finished: Bool) {
        lookTimer?.invalidate()
        lookTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.lookForOffer(finished: finished)
                if !finished, self.dictionary.isWatching { self.look(after: 3, finished: true) }
            }
        }
    }

    private func lookForOffer(finished: Bool) {
        lookTimer?.invalidate()
        guard onScreen, dictionary.isWatching, let known, let found = dictionary.look(known, finished: finished) else { return }
        if found.isLearnt {
            if let slip = found.replacing { takeOut(slip) }
            learn(found.entry)
            trace("learnt a word")
        } else {
            trace("offered a word for the dictionary")
        }
        show(Offer(entry: found.entry, isLearnt: found.isLearnt))
    }

    /// Not the names iOS gives keyboards: the speech model doesn't know those.
    private var known: DictionaryOffer.Known? {
        guard keyboard?.hasFullAccess == true, let autocorrect else { return nil }
        return DictionaryOffer.Known(words: autocorrect.words, own: settings?.words ?? [], never: never, isReal: { [spelling] in spelling.isReal($0) })
    }

    private func show(_ offer: Offer) {
        self.offer = offer
        Self.offered = dictionary.offered
        offerTimer?.invalidate()
        offerTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.clearOffer() }
        }
    }

    private func clearOffer() {
        offerTimer?.invalidate()
        if offer != nil { offer = nil }
    }

    /// The app puts it in the dictionary next time it's used; the keyboard knows it from now.
    private func learn(_ entry: WordEntry) {
        Shared.store?.add(entry)
        settings?.words.append(entry.written)
        useSettings()
        #if KEYBOARD_MIC
        ear.learn(entry)
        #endif
    }

    private func takeOut(_ entry: WordEntry) {
        Shared.store?.remove(entry)
        settings?.words.removeAll { $0 == entry.written }
        useSettings()
        #if KEYBOARD_MIC
        ear.unlearn(entry)
        #endif
    }

    /// Add.
    func addOffer() {
        guard let offer else { return }
        feelTap()
        clearOffer()
        learn(offer.entry)
        show("Added to your dictionary")
        trace("added a word to the dictionary")
    }

    /// Undo.
    func unlearn() {
        guard let offer else { return }
        takeOut(offer.entry)
        dismissOffer(forGood: true)
        show("Undone. Vesper won\u{2019}t learn that one")
        trace("took a word back out of the dictionary")
    }

    /// The cross: fine if it's been learnt, or no if it hasn't, so it isn't asked again.
    func dismissOffer(forGood: Bool = false) {
        guard let offer else { return }
        feelTap()
        clearOffer()
        guard forGood || !offer.isLearnt else { return }
        never.append(offer.entry.written)
        Shared.store?.neverLearn(offer.entry.written)
    }

    /// A word typed right teaches the keys where this person's fingers land (SPEC.md 9.2).
    private func learnTouches() {
        guard let settled = typing.takeSettled(), let places, let placedLayout, TouchHabit.learns(on: placedLayout) else { return }
        habit.learn(settled.word, landed: settled.landed, places: places)
        UserDefaults.standard.set(try? JSONEncoder().encode(habit), forKey: "touchHabit")
    }

    /// The click for a key or a word above them (when Keyboard Clicks is on in the iPhone's
    /// settings), and a light tap only with "Feel the keys" on, as on Apple's keyboard.
    private func feelKey() {
        UIDevice.current.playInputClick()
        if settings?.keyTaps == true { feelTap() }
    }

    /// A light tap for one of Vesper's own buttons, kept ready so it comes at once.
    private func feelTap() {
        tapFeel.impactOccurred()
        tapFeel.prepare()
    }

    /// Only when something changed, so every key isn't redrawn on every tap.
    private func setKeys(_ next: LetterKeys) {
        if next != keys { keys = next }
    }

    /// A capital by itself at the start of a sentence, as the text box asks.
    func updateShift() {
        let before = keyboard?.textDocumentProxy.documentContextBeforeInput
        var next = keys
        next.textChanged(before: before, capitals: capitals)
        setKeys(next)
        let undoable = lastTyped.canUndo(before: before)
        if undoable != canUndo { canUndo = undoable }
    }

    /// What the text box wants: none in email and web address boxes.
    private var capitals: LetterKeys.Capitals {
        guard let proxy = keyboard?.textDocumentProxy else { return .sentences }
        if proxy.keyboardType == .emailAddress || proxy.keyboardType == .URL { return .none }
        switch proxy.autocapitalizationType {
        case .some(UITextAutocapitalizationType.none): return .none
        case .some(.words): return .words
        case .some(.allCharacters): return .all
        default: return .sentences
        }
    }

    /// Delete once, then again and again while held.
    private func startDeleting() {
        guard repeatDelete == nil else { return }
        delete()
        repeatDelete = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.repeatDelete != nil else { return }
                self.repeatDelete = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated {
                        UIDevice.current.playInputClick()
                        self?.delete()
                    }
                }
            }
        }
    }

    private func stopDeleting() {
        repeatDelete?.invalidate()
        repeatDelete = nil
    }

    private func show(_ message: String) {
        note = message
        noteTimer?.invalidate()
        noteTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.note = nil }
        }
    }

    /// How the bars went while listening (SPEC.md 9.2), so a time they didn't show can be looked into.
    func noteBars(_ line: String) { trace(line) }

    private func trace(_ event: String) {
        guard keyboard?.hasFullAccess == true else { return }
        Shared.store?.trace(event, from: "keyboard")
    }
}

/// The iPhone's own spelling checker, asked only before a word is changed, as it knows words
/// and names the list doesn't.
@MainActor
private final class Spelling {
    var british = true { didSet { if british != oldValue { language = nil; last = nil } } }
    private let checker = UITextChecker()

    func warmUp() { _ = isReal("vesperish") }
    private var language: String??
    private var last: (word: String, real: Bool)?

    func isReal(_ word: String) -> Bool {
        if let last, last.word == word { return last.real }
        guard let language = chosen else { return false }
        let real = !isWrong(word, language)
        last = (word, real)
        return real
    }

    /// UK or US English, or whichever English the iPhone has. None if it can't tell a
    /// made-up word from a real one, or nothing would ever be corrected.
    private var chosen: String? {
        if let language { return language }
        let all = UITextChecker.availableLanguages
        let first = british ? "en_GB" : "en_US"
        let found = ([first] + all.filter { $0.hasPrefix("en") }).first { all.contains($0) && isWrong("qzxwvkj", $0) }
        language = .some(found)
        return found
    }

    private func isWrong(_ word: String, _ language: String) -> Bool {
        checker.rangeOfMisspelledWord(in: word, range: NSRange(location: 0, length: word.utf16.count), startingAt: 0, wrap: false, language: language).location != NSNotFound
    }
}
