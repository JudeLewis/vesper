import VesperCore
import SwiftUI
import UIKit

/// The Vesper keyboard (SPEC.md 9.2 to 9.4). It can't use the microphone, so
/// it asks the Vesper app to listen and types what comes back.
final class KeyboardViewController: UIInputViewController {
    private lazy var talker = KeyboardTalker(keyboard: self)

    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: KeyboardView(talker: talker))
        host.view.backgroundColor = .clear
        // A second finger can press a key before the first lifts, as in fast typing.
        host.view.isMultipleTouchEnabled = true
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        let height = view.heightAnchor.constraint(equalToConstant: 268)
        height.priority = .defaultHigh + 1
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            height,
        ])
        host.didMove(toParent: self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        talker.appeared()
    }

    /// The text before the cursor may only be known once the keyboard is on screen.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        talker.updateShift()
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
    /// How loud the voice is, 0 to 1, for the starlings.
    private(set) var level: Float = 0
    /// The last few words said (SPEC.md 9.2).
    private(set) var heard: String?
    /// Casual style (SPEC.md 4.7): kept between uses.
    var casual = UserDefaults.standard.bool(forKey: "casual") {
        didSet {
            UserDefaults.standard.set(casual, forKey: "casual")
            show(casual ? "Casual: no capital at the start, no full stop at the end." : "Normal capitals and full stops.")
        }
    }

    /// The letters page, or numbers and punctuation (SPEC.md 9.2). Letters each time it opens.
    var letters = true
    /// The letters page's shift key and automatic capitals. Never keeps what was typed.
    private(set) var keys = LetterKeys()
    /// A key was pressed in the last few seconds, so the bar shows suggestions.
    private(set) var isTyping = false
    private(set) var suggestions: [Suggestion] = []
    /// The cursor is still straight after a dictation, so the bar shows undo.
    private(set) var canUndo = false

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
    @ObservationIgnored private var noteTimer: Timer?
    @ObservationIgnored private var typingTimer: Timer?
    /// The keys as drawn, told straight away which are pressed.
    @ObservationIgnored weak var keysView: KeysView?
    /// The fingers on the keys.
    @ObservationIgnored private var touches = KeyTouches() { didSet { showTouches() } }
    /// The word being typed, for autocorrect and suggestions: in memory only.
    @ObservationIgnored private var typing = KeyTyping()
    /// The word list, once it's read. Until then the keys are plain ones.
    @ObservationIgnored private var autocorrect: Autocorrect?
    @ObservationIgnored private var places: LetterPlaces?
    @ObservationIgnored private var placedLayout: KeyboardLayout?
    @ObservationIgnored private var settings: KeyboardSettings?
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
        ear.heardLevel = { [weak self] in self?.level = min(1, max(0, $0)) }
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
    /// ✨ for Command Mode (SPEC.md 9.7).
    var showsCommand: Bool { KeyboardLink.showsCommand(in: appState, ai: aiOn) }
    private var aiOn = false
    /// The recording being made or written is a Command Mode instruction.
    private(set) var isCommand = false

    func appeared() {
        onScreen = true
        shown = nil
        letters = true
        tapFeel.prepare()
        updateShift()
        prepareTyping()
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
    }

    func disappeared() {
        #if KEYBOARD_MIC
        ear.disappeared()
        #endif
        poll?.invalidate()
        poll = nil
        letGoOfKeys()
        typing = KeyTyping()
        stopTyping()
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
        if Listening.screen(in: state) == nil {
            if heard != nil { heard = nil }
        } else if state == appState, heard != status?.heard {
            heard = status?.heard
        }
        let newLevel: Float = if state != .listening { 0 } else if appState == .listening { min(1, max(0, status?.level ?? 0)) } else { level }
        if level != newLevel { level = newLevel }
        if let change = screen.keepOn(ScreenAwake.inKeyboard(state, onScreen: onScreen) || (earIsGettingReady && onScreen)) { trace(change) }

        typeLive()

        let delivery = wait.deliver(status?.result)
        if delivery != .nothing {
            typing.forget()
            stopTyping()
        }
        defer { if delivery != .nothing { updateShift() } }
        switch delivery {
        case .type(let text, let pressEnter) where status?.result.map({ live.typedSome(of: $0.id) }) == true:
            // Part of it is typed already: make what's typed match the finished text.
            let proxy = keyboard?.textDocumentProxy
            let target = Tidy.spaceInFront(of: text, after: liveBefore) + Tidy.forInsertion(text, pressEnter: pressEnter)
            if let id = status?.result?.id, let edit = live.show(target, recording: id, before: proxy?.documentContextBeforeInput, final: true) {
                apply(edit)
            }
            if live.stopped {
                show("Typing stopped part way, as the cursor moved. The whole dictation is in Recent in the Vesper app.")
                trace("live typing stopped part way")
            } else {
                if pressEnter { proxy?.insertText("\n") }
                landedFeel.impactOccurred()
                lastTyped.typed(pressEnter ? "" : target)
                trace("typed \(text.count) characters as you spoke\(pressEnter ? ", then Return" : "")")
            }
        case .type where status?.result?.typedLive == true && status?.result?.id != liveRecording:
            // Another keyboard (before it was closed) typed part of it already: typing it all
            // here would double that part.
            show("Part of it was typed as you spoke. The whole dictation is in Recent in the Vesper app.")
            trace("finished text not typed: another keyboard typed part of it")
        case .type(let text, let pressEnter):
            type(dictation: text, pressEnter: pressEnter)
        case .replace(let text):
            // Only over the text that was selected: if the cursor moved meanwhile,
            // the answer would land in the wrong place.
            guard let proxy = keyboard?.textDocumentProxy, proxy.selectedText == commandSelection else {
                show("The selection changed, so the answer wasn't typed. It's in Recent in the Vesper app.")
                trace("answer not typed: the selection changed")
                break
            }
            proxy.insertText(text)
            landedFeel.impactOccurred()
            lastTyped.typed(text, replacing: commandSelection)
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
        } else {
            lastTyped.typed(typed)
        }
        trace("typed \(text.count) characters\(pressEnter ? ", then Return" : "")")
    }

    #if KEYBOARD_MIC
    /// A dictation the keyboard heard and wrote by itself (SPEC.md 9.8).
    private func typeOwn(_ dictation: Dictation) {
        guard !dictation.text.isEmpty || dictation.pressEnter else { return show("Didn't catch that.") }
        typing.forget()
        stopTyping()
        type(dictation: dictation.text, pressEnter: dictation.pressEnter)
        updateShift()
    }
    #endif

    func talk() {
        refresh()
        #if KEYBOARD_MIC
        if KeyboardEar.takesTap(app: appState, ear: ear.phase) {
            tapFeel.impactOccurred()
            if ear.phase == .listening {
                ear.finish()
            } else {
                ear.start(casual: casual, before: keyboard?.textDocumentProxy.documentContextBeforeInput.map { String($0.suffix(300)) })
            }
            return
        }
        #endif
        switch KeyboardLink.tap(in: state) {
        case .openApp:
            trace("opening the app")
            if keyboard?.openVesper() != true { show("Open the Vesper app to turn it on.") }
        case .send(let kind):
            tapFeel.impactOccurred()
            // The text before the cursor goes with a start (SPEC.md 4.12), for the capital and names.
            let before = kind == .start ? keyboard?.textDocumentProxy.documentContextBeforeInput : nil
            let request = KeyboardRequest(id: KeyboardRequest.newID(), kind: kind, casual: casual, before: before)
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
        refresh()
        guard showsCommand else { return }
        tapFeel.impactOccurred()
        let selected = keyboard?.textDocumentProxy.selectedText
        let selection = selected?.isEmpty == false ? selected : nil
        commandSelection = selection
        send(KeyboardRequest(id: KeyboardRequest.newID(), kind: .command, casual: casual, selection: selection))
    }

    /// "again": the last dictation, typed again where the cursor is now (SPEC.md 9.4).
    func typeAgain() {
        tapFeel.impactOccurred()
        guard keyboard?.hasFullAccess == true else {
            show("Vesper needs Full Access: open the Vesper app and follow Setting up.")
            return
        }
        guard let text = Shared.store?.last(), !text.isEmpty, let proxy = keyboard?.textDocumentProxy else {
            show("Nothing to type yet.")
            return
        }
        let typed = Tidy.forInsertion(text, after: proxy.documentContextBeforeInput)
        typing.forget()
        proxy.insertText(typed)
        lastTyped.typed(typed)
        updateShift()
        trace("typed the last dictation again")
    }

    func cancel() {
        tapFeel.impactOccurred()
        #if KEYBOARD_MIC
        if ear.phase == .listening { return ear.cancel() }
        #endif
        send(KeyboardRequest(id: KeyboardRequest.newID(), kind: .cancel))
    }

    /// The "turn mic off" button: ends the session, so the orange dot goes.
    func turnMicOff() {
        tapFeel.impactOccurred()
        send(KeyboardRequest(id: KeyboardRequest.newID(), kind: .turnOff))
        show("Microphone off. Tap the mic to turn Vesper on again.")
    }

    /// Takes the last dictation back out, if the cursor is still straight after it.
    func undo() {
        tapFeel.impactOccurred()
        guard let proxy = keyboard?.textDocumentProxy, let undo = lastTyped.undo(before: proxy.documentContextBeforeInput) else {
            show("Nothing to undo.")
            return
        }
        typing.forget()
        for _ in 0..<undo.delete { proxy.deleteBackward() }
        if !undo.retype.isEmpty { proxy.insertText(undo.retype) }
        updateShift()
        trace(undo.retype.isEmpty ? "undid a dictation" : "undid a command, selected text put back")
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

    func touchBegan(_ id: Int, at point: CGPoint, time: TimeInterval, on layout: KeyboardLayout) {
        perform(touches.finishOthers())
        guard var kind = layout.key(at: point)?.kind else { return }
        var swipeFrom: CGFloat?
        if case .letter(let under) = kind, let autocorrect, let places, !plainText {
            swipeFrom = layout.keyWidth * (typing.isMidWord ? KeyTouches.swipeMidWord : KeyTouches.swipe)
            let soFar = typing.soFar(before: keyboard?.textDocumentProxy.documentContextBeforeInput)
            kind = .letter(SmartKeys.letter(at: point, under: under, places: places, chances: autocorrect.words.nextLetter(after: soFar)))
        }
        perform(touches.began(id, on: kind, at: point, time: time, swipeFrom: swipeFrom))
    }

    func touchMoved(_ id: Int, through points: [SwipePoint], on layout: KeyboardLayout) {
        // All at once, so they're drawn once.
        var next = touches
        for point in points { next.moved(id, to: point.place, time: point.time, on: layout) }
        touches = next
    }

    func touchEnded(_ id: Int) { perform(touches.ended(id)) }
    func touchCancelled(_ id: Int) { perform(touches.cancelled(id)) }

    func letGoOfKeys() {
        touches = KeyTouches()
        stopDeleting()
    }

    private func showTouches() {
        keysView?.show(pressed: touches.pressed, raised: touches.raised, trail: touches.trail)
    }

    private func perform(_ effects: [KeyTouches.Effect]) {
        for effect in effects {
            switch effect {
            // Undo and again give their own tap.
            case .pressed(.undo), .pressed(.again): break
            case .pressed: feelTap()
            case .act(.delete, _): startDeleting()
            case .act(let kind, let point): act(kind, at: point)
            case .swipe(let points): typeSwipe(points)
            case .stopDeleting: stopDeleting()
            }
        }
    }

    /// What a key does. VoiceOver presses keys this way too.
    func act(_ kind: KeyKind, at point: CGPoint?) {
        // The first delete would take the selected text, not the word before it.
        if hasSelection { typing.forget() }
        switch kind {
        case .letter(let letter): typeLetter(letter, at: point)
        case .character(let mark): type(mark)
        case .space: type(" ")
        case .newLine: type("\n")
        case .delete: delete()
        case .shift: tapShift()
        case .globe: keyboard?.advanceToNextInputMode()
        case .undo: undo()
        case .again: typeAgain()
        case .page(let letters): self.letters = letters
        }
    }

    /// A letter from the letters page, a capital if shift is on.
    private func typeLetter(_ letter: String, at point: CGPoint?) {
        var next = keys
        apply(typing.letter(next.type(letter), at: point), keys: next)
        showSuggestions()
    }

    /// A word swiped across the letters (SPEC.md 9.2).
    private func typeSwipe(_ points: [SwipePoint]) {
        guard let autocorrect, let places, let swipe = Swipe(points, places: places) else { return }
        if hasSelection { typing.forget() }
        var next = keys
        let proxy = keyboard?.textDocumentProxy
        let found = next.type(words: autocorrect.words(for: swipe), before: proxy?.documentContextBeforeInput, capitals: capitals)
        apply(typing.swipe(found, before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput, at: .now, help: help), keys: next)
        showSuggestions()
    }

    /// Space, return, a number or a mark, after correcting the word it ends.
    private func type(_ mark: String) {
        let proxy = keyboard?.textDocumentProxy
        apply(typing.mark(mark, before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput, at: .now, help: help))
        // Back to the letters, as on Apple's keyboard.
        if !letters, mark == " " || mark == "'" { letters = true }
        showSuggestions()
    }

    private var hasSelection: Bool { keyboard?.textDocumentProxy.selectedText?.isEmpty == false }

    private func delete() {
        if hasSelection { typing.forget() }
        apply(typing.delete(before: keyboard?.textDocumentProxy.documentContextBeforeInput))
        showSuggestions()
    }

    func pick(_ suggestion: Suggestion) {
        feelTap()
        let proxy = keyboard?.textDocumentProxy
        apply(typing.pick(suggestion, before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput))
        showSuggestions()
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
        useSettings()
        if autocorrect == nil, let file = Bundle.main.url(forResource: "words", withExtension: "txt") {
            Task { [weak self] in
                let words = await Task.detached(priority: .userInitiated) { (try? Data(contentsOf: file)).map(TypingWords.init) }.value
                guard let self, let words, self.autocorrect == nil else { return }
                self.autocorrect = Autocorrect(words: words)
                self.useSettings()
                // Its first answer is slow: better now than in the middle of a word.
                try? await Task.sleep(for: .milliseconds(400))
                self.spelling.warmUp()
            }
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
        let british = settings?.british ?? English.britishByDefault(region: Locale.current.region?.identifier)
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
        return KeyTyping.Help(autocorrect: autocorrect, places: places, isReal: { [spelling] in spelling.isReal($0) })
    }

    /// The words above the keys, after a key; they go a few seconds after the last one.
    private func showSuggestions() {
        updateSuggestions()
        guard help != nil || !suggestions.isEmpty else { return stopTyping() }
        if !isTyping { isTyping = true }
        typingTimer?.invalidate()
        typingTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.stopTyping() }
        }
    }

    private func updateSuggestions() {
        let proxy = keyboard?.textDocumentProxy
        let next = hasSelection ? [] : typing.suggestions(before: proxy?.documentContextBeforeInput, after: proxy?.documentContextAfterInput, help: help)
        if next != suggestions { suggestions = next }
    }

    private func stopTyping() {
        typingTimer?.invalidate()
        typingTimer = nil
        if isTyping { isTyping = false }
        if !suggestions.isEmpty { suggestions = [] }
    }

    /// The text or the cursor changed, by a key or by something else.
    func textChanged() {
        typing.textChanged(before: keyboard?.textDocumentProxy.documentContextBeforeInput)
        updateShift()
        if isTyping { updateSuggestions() }
    }

    /// A light tap, kept ready so it comes at once.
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
                    MainActor.assumeIsolated { self?.delete() }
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
