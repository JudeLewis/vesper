import Contacts
import AppKit
import CoreAudio
import VesperCore
import VesperSpeech
import VesperUI
import ServiceManagement
import SwiftUI

/// Runs Vesper: the menu bar icon, the Fn double tap and hold, and each
/// dictation from microphone to pasted text.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum Loading: Equatable {
        case loading
        case ready
        case failed
    }

    /// A recording stops by itself after this long, so a forgotten one can't run all day.
    private static let longestRecording: Duration = .seconds(15 * 60)

    private var statusItem: NSStatusItem!
    private let keys = FnKeyMonitor()
    private let transcriber = Transcriber()
    /// Hebrew's own model (SPEC.md 4.14), downloaded only once Hebrew is chosen.
    private let hebrew = HebrewTranscriber(models: Settings.modelsFolder)
    private let pill = Pill()
    private var flow = DictationFlow()
    private var loading: Loading = .loading { didSet { updateIcon() } }
    /// Counts loads, so a try that's been overtaken by a newer load does nothing.
    private var loadNumber = 0
    private var recorder: Recorder?
    private var levelTimer: Timer?
    private var limitTask: Task<Void, Never>?
    private var accessibilityTimer: Timer?
    /// The last recording, kept if it couldn't be turned into text, so it can be tried again.
    private var unsent: (samples: [Float], sampleRate: Double, louder: Louder?)?
    /// Whisper mode's Automatic (SPEC.md 3.4): the whisper check, how many samples of this
    /// recording it has heard, and the timer that gives it the rest twice a second.
    private var whisperEar: WhisperEar?
    private var whisperHeard = 0
    private var whisperTimer: Timer?
    /// The samples at the start that can hold the Tink, heard by the microphone: left out when
    /// judging a whisper and how loud it is (SPEC.md 3.4).
    private var startSound = 0
    /// Made louder, judged after the start sound (SPEC.md 3.4).
    struct Louder { var after: Int }
    /// The app in front when listening started: it decides the writing style.
    private var dictatingInto: String?
    /// The volume before Vesper turned it down, what the device then reported,
    /// and which device it was (the output can change mid-dictation).
    private var ducked: (original: Float, lowered: Float, device: AudioDeviceID)?
    private var quitSignal: DispatchSourceSignal?
    private var wordsWindow: NSWindow?
    private var wordsModel: WordsModel?
    /// The set-up window (SPEC.md 7.5), made the first time it opens.
    private var setUpWindow: SetUpWindow?
    /// Automatic updates (SPEC.md 10.1); does nothing in a copy without an update key.
    private var updates: Updates?
    /// This dictation is a Command Mode instruction, not text to paste.
    private var commandMode = false
    /// Type as I speak (SPEC.md 2.9), while it's typing this dictation.
    private var liveTyper: LiveTyper?
    /// This dictation is going into an email (SPEC.md 4.9).
    private var dictatingEmail = false
    /// The text just before the cursor when listening started (SPEC.md 4.12), read in the
    /// background; nil when the app doesn't say. Never logged or saved.
    private var textBeforeCursor: String?
    private var lastPasteAgain = Date.distantPast
    /// The last dictation as it went in (SPEC.md 2.11, 2.7), and the box it went into, to read
    /// back once for corrections (4.2).
    private var lastDictation: LastDictation?
    private var lastField: Field?
    private var correctionCheck: Task<Void, Never>?
    private var corrections: CorrectionWatch?
    /// Words learnt from corrections, and when, which the menu can undo (SPEC.md 4.2).
    private var learntWords: [(entry: WordEntry, at: Date)] = []
    private var commonWords: TypingWords?
    /// The word list as it was when the speech model was last told which words to listen for.
    private var listenedFor: [WordEntry]?
    /// Word list fixes spotted in your corrections, offered at the top of the menu (SPEC.md 4.2).
    private var offeredFixes: [WordEntry] = []
    /// The AI tidy-up was skipped last time, so the pill doesn't say it again and again (SPEC.md 4.11).
    private var aiSkippedLastTime = false
    /// Whether Type as I speak's latest reading left out a quieter voice (SPEC.md 4.10).
    private var liveLeftOutQuieter = false
    /// What was said in it, for the statistics.
    private var liveSaid = ""
    private var learningNames = false
    /// The question on the pill about a spoken edit (SPEC.md 4.13), when it was asked and who's waiting.
    private var question: (asked: TimeInterval, waiting: CheckedContinuation<Bool, Never>)?
    private var undoing = false
    /// Fix last dictation's window (SPEC.md 4.2).
    private let fixWindow = FixWindow()
    /// No key pressed and no click since the last dictation went in, so the cursor is still after it,
    /// even in an app whose text box can't be read.
    private var untouched = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        Settings.settleFirstLaunch()
        Settings.registerDefaults()

        NSApp.mainMenu = Self.hiddenMainMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()

        keys.onDoubleTap = { [weak self] in self?.toggle() }
        keys.onEscape = { [weak self] in self?.cancel() }
        keys.onHoldStarted = { [weak self] in self?.holdStarted() }
        keys.onHoldEnded = { [weak self] in self?.holdEnded() }
        keys.onHoldCancelled = { [weak self] in self?.holdCancelled() }
        keys.onSingleTap = { [weak self] in self?.singleTap() }
        keys.onCommandHoldStarted = { [weak self] in self?.commandHoldStarted() }
        // With a question on the pill, any shortcut is just a no (SPEC.md 4.13).
        keys.onPasteAgain = { [weak self] in
            guard let self, !answer(.otherKeyOrClick) else { return }
            pasteAgain()
        }
        keys.onUndo = { [weak self] in
            guard let self, !answer(.otherKeyOrClick) else { return }
            undoLast()
        }
        keys.onFix = { [weak self] in
            guard let self, !answer(.otherKeyOrClick) else { return }
            openFix()
        }
        keys.onCursorMayMove = { [weak self] in
            self?.untouched = false
            self?.answer(.otherKeyOrClick)
            self?.liveTyper?.cursorMayHaveMoved()
        }
        keys.takesEscape = { [weak self] in self?.question != nil }
        keys.holdToTalk = Settings.holdToTalk
        keys.commandMode = Settings.commandMode

        turnOnOpenAtLoginOnce()
        putVolumeBackAfterCrash()
        // install.sh replaces Vesper with a quit signal: quit properly, so the volume goes back.
        signal(SIGTERM, SIG_IGN)
        quitSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        quitSignal?.setEventHandler { NSApp.terminate(nil) }
        quitSignal?.resume()
        loadModel()
        startWatchingKeys()
        if setUpNow.opensAtLaunch { openSetUp() }
        updates = Updates()
    }

    func applicationWillTerminate(_ notification: Notification) {
        turnMusicBackUp()
        Paster.putBackNow()
    }

    // MARK: Setting up (SPEC.md 7)

    /// Watches the keyboard if Accessibility allows it already. macOS's questions come from
    /// the set-up window's buttons, so nothing pops up before Vesper has said why.
    private func startWatchingKeys() {
        log.notice("Started. Microphone: \(Permissions.microphoneAllowed), Accessibility: \(AXIsProcessTrusted()), Fn does nothing: \(Permissions.fnKeyDoesNothing)")
        if !keys.start() { watchForAccessibility() }
    }

    /// Vesper shows no menu bar of its own, but its windows (the set-up window's "Try it" box,
    /// the word list) still need ⌘V, ⌘C, ⌘X, ⌘A, ⌘Z and ⌘W, which macOS finds through the
    /// main menu. Without it, a dictation into the "Try it" box would never arrive.
    private static func hiddenMainMenu() -> NSMenu {
        let app = NSMenu(title: "Vesper")
        app.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z").keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let main = NSMenu()
        for submenu in [app, edit] {
            let holder = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            holder.submenu = submenu
            main.addItem(holder)
        }
        return main
    }

    /// macOS doesn't say when Accessibility is switched on, so keep checking.
    private func watchForAccessibility() {
        guard accessibilityTimer == nil else { return }
        accessibilityTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.retryKeyMonitor() }
        }
    }

    private func retryKeyMonitor() {
        guard keys.start() else { return }
        accessibilityTimer?.invalidate()
        accessibilityTimer = nil
        if setUpWindow?.isOpen == true {
            setUpWindow?.refresh()  // the step ticks itself
        } else {
            pill.flash("Vesper is ready. Double-tap Fn to talk.", seconds: 4)
        }
    }

    /// How setting up stands now, for the set-up window and the menu.
    private var setUpNow: SetUp {
        let model: SetUp.Model = switch loading {
        case .loading: .loading
        case .ready: .ready
        case .failed: .failed
        }
        var state = SetUp(microphone: Permissions.microphone, watchingKeys: keys.isRunning, accessibilityAllowed: AXIsProcessTrusted(),
                          fnKeyDoesNothing: Permissions.fnKeyDoesNothing, model: model, askedForAccessibility: Settings.askedForAccessibility)
        state.accessibilityName = SetUp.accessibilityName(macOS: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
        return state
    }

    @objc private func openSetUp() {
        if setUpWindow == nil {
            setUpWindow = SetUpWindow(read: { [unowned self] in setUpNow },
                                      act: { [weak self] step, action in self?.setUp(step, action) })
        }
        setUpWindow?.show()
    }

    /// A step's button in the set-up window.
    private func setUp(_ step: SetUpStep, _ action: SetUpAction) {
        log.notice("Set-up: \(String(describing: step), privacy: .public), \(String(describing: action), privacy: .public)")
        switch (step, action) {
        case (.microphone, .ask):
            Task {
                await Permissions.askForMicrophone()
                setUpWindow?.refresh()
            }
        case (.microphone, .openSettings):
            Permissions.openMicrophoneSettings()
        case (.accessibility, .ask):
            if AXIsProcessTrusted() { _ = CGRequestListenEventAccess() } else { Permissions.askForAccessibility() }
            Settings.askedForAccessibility = true
            watchForAccessibility()
        case (.accessibility, .openSettings):
            if AXIsProcessTrusted() {
                // Puts Vesper in Input Monitoring's list, so there's a switch to turn on.
                _ = CGRequestListenEventAccess()
                Permissions.openInputMonitoringSettings()
            } else {
                Permissions.openAccessibilitySettings()
            }
            watchForAccessibility()
        case (.fnKey, _):
            Permissions.openKeyboardSettings()
        case (.speechModel, .tryAgain):
            loadModel()
        case (_, .none), (.speechModel, _), (_, .tryAgain):
            break
        }
        setUpWindow?.refresh()
    }

    // MARK: Dictation

    private func toggle() {
        perform(flow.toggle())
    }

    private func perform(_ action: DictationAction) {
        log.notice("Action: \(String(describing: action), privacy: .public)")
        switch action {
        case .startRecording: startRecording()
        case .stopAndTranscribe: stopAndTranscribe()
        case .cancelRecording: cancelled()
        case .nothing: break
        }
        updateIcon()
    }

    /// Fn held on its own: listen until it's let go (rules in DictationFlow).
    private func holdStarted() { perform(flow.holdStarted()) }
    private func holdEnded() { perform(flow.holdEnded()) }
    private func holdCancelled() { perform(flow.holdCancelled()) }

    /// Fn and Control held: listen for an instruction (SPEC.md 2.7).
    private func commandHoldStarted() {
        guard flow.phase == .idle else { return }
        guard OnDeviceAI.isAvailable else {
            pill.flash(OnDeviceAI.message(for: OnDeviceAI.Problem.unavailable), seconds: 5)
            return
        }
        commandMode = true
        perform(flow.holdStarted())
        if flow.phase != .recording { commandMode = false }
    }

    private func cancel() {
        if answer(.escape) { return }
        perform(flow.cancel())
    }

    /// A single tap of Fn while listening: pause, or carry on (SPEC.md 2.10). With a question on
    /// the pill, it's a yes (4.13).
    private func singleTap() {
        if answer(.singleTap) { return }
        guard let recorder, flow.singleTap() else { return }
        recorder.paused = flow.paused
        log.notice("\(self.flow.paused ? "Paused" : "Carrying on", privacy: .public)")
        pill.show(flow.paused ? .message("Paused. Tap Fn to carry on.") : .listening)
        updateIcon()
    }

    private func cancelled() {
        commandMode = false
        stopWatching()
        turnMusicBackUp()
        _ = recorder?.stop()
        recorder = nil
        if let live = liveTyper, !live.typed.isEmpty {
            live.stop()
            liveTyper = nil
            pill.flash("Stopped. What's typed stays.", seconds: 2)
            return
        }
        liveTyper?.stop()
        liveTyper = nil
        pill.flash("Cancelled", seconds: 1.2)
    }

    private func startRecording() {
        guard Permissions.microphoneAllowed else {
            log.notice("Can't record: microphone not allowed")
            commandMode = false
            flow.finished()
            pill.flash("Vesper needs your mic. Click the Vesper icon in the menu bar.", seconds: 5)
            return
        }
        // Only look at the microphones when there's a choice to make.
        let lidClosed = Microphones.lidClosed
        let mic = Settings.microphoneUID == nil && !lidClosed ? nil : MicChoice.pick(
            from: Microphones.all(), chosen: Settings.microphoneUID, lidClosed: lidClosed,
            defaultIsBuiltIn: Microphones.defaultIsBuiltIn)
        do {
            if let mic {
                // A chosen mic that won't start falls back to the Mac's default.
                if let chosen = try? Recorder(device: mic.id) {
                    log.notice("Using microphone: \(mic.name, privacy: .public)")
                    recorder = chosen
                } else {
                    log.notice("Couldn't use \(mic.name, privacy: .public); using the default microphone")
                    recorder = try Recorder()
                }
            } else {
                recorder = try Recorder()
            }
        } catch {
            log.error("Microphone failed to start: \(error.localizedDescription)")
            commandMode = false
            flow.finished()
            pill.flash("The mic didn't start. Try again in a moment.", seconds: 4)
            return
        }
        let front = NSWorkspace.shared.frontmostApplication
        dictatingInto = front?.bundleIdentifier
        // Before anything new goes in, look at what happened to the last dictation (SPEC.md 4.2).
        checkForCorrections()
        listenForWords()
        spotEmail(in: front)
        readTextBeforeCursor()
        startSound = Settings.sounds ? Int(Loudness.startSound * (recorder?.sampleRate ?? 0)) : 0
        playSound("Tink")
        pill.show(.listening)
        listenForWhispers()
        // Waking the model for the tidy-up wakes it for spoken edits too. Not when none of the
        // languages you speak is one it knows (SPEC.md 4.14); English first if it's ticked.
        let languages = Settings.languages
        if Settings.aiTidy || (Settings.spokenEdits && !Settings.typeAsISpeak), !commandMode, languages.anyTidiedByAI {
            OnDeviceAI.warmUpTidy(british: Settings.british, language: languages.list.first(where: \.isTidiedByAI) ?? .english)
        }
        // After the Tink, so it isn't turned down too.
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, self.flow.phase == .recording else { return }
            self.turnMusicDown()
        }

        levelTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let recorder = self.recorder, !self.flow.paused else { return }
                self.pill.push(level: recorder.level)
            }
        }
        limitTask = Task { [weak self] in
            try? await Task.sleep(for: Self.longestRecording)
            guard !Task.isCancelled else { return }
            self?.toggle()
        }
        startTypingLive()
    }

    /// Whisper mode's Automatic (SPEC.md 3.4): listens for a whisper as the recording comes in.
    private func listenForWhispers() {
        whisperTimer?.invalidate()
        whisperTimer = nil
        whisperEar = nil
        whisperHeard = startSound
        guard Settings.whisper == .automatic, let recorder else { return }
        whisperEar = WhisperEar(sampleRate: recorder.sampleRate)
        whisperTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.hearWhispers() }
        }
    }

    /// The part of the recording the whisper check hasn't heard yet; `all` is the whole recording once stopped.
    private func hearWhispers(in all: [Float]? = nil) {
        guard var ear = whisperEar else { return }
        let new: [Float]
        if let all {
            new = whisperHeard < all.count ? Array(all[whisperHeard...]) : []
        } else if let recorder {
            new = recorder.heard(from: whisperHeard)
        } else {
            return
        }
        whisperHeard += new.count
        let before = ear.isWhispering
        ear.hear(new)
        whisperEar = ear
        guard ear.isWhispering != before else { return }
        log.notice("\(ear.isWhispering ? "Heard a whisper: making it louder" : "Not a whisper after all", privacy: .public)")
        pill.whispering(Settings.whisper.shows(whispering: ear.isWhispering))
    }

    /// Whether this dictation is made louder: Whisper mode on Always, or on Automatic once it's heard a whisper.
    private var louder: Louder? {
        let mode = Settings.whisper
        return mode.boosts(whispering: whisperEar?.isWhispering ?? false) ? Louder(after: mode.judgedAfter(startSound: startSound)) : nil
    }

    /// Emails (SPEC.md 4.9): a mail app is known straight away; for a browser the
    /// window title says whether it's Gmail or Outlook, read in the background.
    private func spotEmail(in app: NSRunningApplication?) {
        let bundleID = app?.bundleIdentifier
        dictatingEmail = Settings.layOutEmails && !commandMode && EmailLayout.isEmail(app: bundleID, windowTitle: nil)
        guard Settings.layOutEmails, !commandMode, let app, let bundleID, EmailLayout.browsers.contains(bundleID) else { return }
        let pid = app.processIdentifier
        Task { [weak self] in
            let title = await Task.detached { Selection.windowTitle(of: pid) }.value
            guard let self, self.flow.phase == .recording, self.dictatingInto == bundleID else { return }
            self.dictatingEmail = EmailLayout.isEmail(app: bundleID, windowTitle: title)
            if self.dictatingEmail { log.notice("Writing an email") }
        }
    }

    /// The text before the cursor (SPEC.md 4.12), read off the main thread, as a busy app
    /// can be slow to answer. Not for Command Mode, which works on the selection instead.
    private func readTextBeforeCursor() {
        textBeforeCursor = nil
        guard !commandMode, AXIsProcessTrusted() else { return }
        let app = dictatingInto
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        Task { [weak self] in
            let before = await Task.detached { Selection.textBeforeCursor(in: pid) }.value
            guard let self, self.flow.phase == .recording, self.dictatingInto == app else { return }
            self.textBeforeCursor = before
            // Never the words: only whether it could be read, and where the cursor is.
            let found = before == nil ? "the app didn't say" : BeforeCursor.isMidSentence(before) ? "mid-sentence" : "not mid-sentence"
            log.notice("Text before the cursor: \(found, privacy: .public)")
        }
    }

    /// Type as I speak (SPEC.md 2.9): not for Command Mode, and only once the
    /// model is ready and Vesper may press keys; otherwise it's pasted at the end.
    private func startTypingLive() {
        // Not in Hebrew alone, whose model writes once you stop (SPEC.md 4.14).
        guard Settings.typeAsISpeak, Settings.languages.typesAsYouSpeak, !commandMode, loading == .ready, AXIsProcessTrusted(), let recorder else { return }
        let style = Settings.appStyles.style(for: dictatingInto)
        let quiet = Settings.ignoreQuieterVoices
        let words = Settings.words()
        let snippets = Settings.snippets
        let british = Settings.british
        let languages = Settings.languages
        let last = Settings.lastLanguage
        let model = Settings.model
        let hebrew = hebrew
        // The text before the cursor as it was at the first words typed, and never changed after:
        // if it came later, the start would be retyped, and it could include Vesper's own typing.
        var before: String??
        // Whether it's an email may only be known a moment after listening starts.
        let shaped = { [weak self] (said: String) -> Dictation in
            self?.liveSaid = said
            if before == nil { before = .some(self?.textBeforeCursor) }
            let before = before ?? nil
            let dictation = Tidy.dictation(
                said, words: words, snippets: snippets, british: british, languages: languages, last: last,
                email: self?.dictatingEmail ?? false, style: style, before: before)
            // A space in front in the middle of a sentence, typed with the words (SPEC.md 4.12).
            return Dictation(text: Tidy.spaceInFront(of: dictation.text, after: before) + dictation.text, pressEnter: dictation.pressEnter)
        }
        // Hebrew among other languages: what Ultra wasn't sure of waits for Hebrew's model at the end.
        let atEnd: (([HeardWord], [Float], Double) async -> Dictation)? = languages.hebrewToo ? { [weak self] heard, samples, rate in
            let kept = quiet ? QuietVoices.keep(heard) : heard
            // The note on the pill goes by the last reading (SPEC.md 4.10).
            self?.liveLeftOutQuieter = kept.count < heard.count
            let rewritten = await hebrew.rewrite(kept, in: samples, sampleRate: rate)
            if rewritten.count == 0 { self?.prepareHebrewToo() }
            return shaped(model.withoutFillers(rewritten.text, among: languages))
        } : nil
        liveTyper = LiveTyper(
            recorder: recorder, transcriber: transcriber, model: model, louder: { [weak self] in self?.louder?.after }, app: dictatingInto,
            shapeAtEnd: atEnd
        ) { [weak self] heard in
            let kept = quiet ? QuietVoices.keep(heard) : heard
            self?.liveLeftOutQuieter = kept.count < heard.count
            let shown = languages.hebrewToo ? LanguageMix.sure(kept) : kept
            return shaped(model.withoutFillers(shown.map(\.text).joined(separator: " "), among: languages))
        }
        liveLeftOutQuieter = false
        liveSaid = ""
        liveTyper?.start()
    }

    private func stopAndTranscribe() {
        stopWatching()
        // The kind of dictation goes with the recording from here on, not in a loose flag.
        let isCommand = commandMode
        commandMode = false
        guard let recorder else {
            flow.finished()
            return
        }
        self.recorder = nil
        if let live = liveTyper {
            liveTyper = nil
            let seconds = recorder.stopListening()
            if Settings.keepRecordings {
                let samples = recorder.heard().samples, rate = recorder.sampleRate, model = Settings.model, folder = Settings.recordingsFolder
                Task.detached { Self.keep(samples, sampleRate: rate, model: model.rawValue, heard: "(typed as you spoke)", in: folder) }
            }
            log.notice("Recorded \(seconds, format: .fixed(precision: 1)) s, typing as you spoke")
            turnMusicBackUp()
            playSound("Pop")
            pill.show(.working("Writing"))
            Task { await finishTypingLive(live, seconds: seconds) }
            return
        }
        let samples = recorder.stop()
        log.notice("Recorded \(Double(samples.count) / recorder.sampleRate, format: .fixed(precision: 1)) s at \(Int(recorder.sampleRate)) Hz")
        hearWhispers(in: samples)
        turnMusicBackUp()
        playSound("Pop")
        transcribe(samples, sampleRate: recorder.sampleRate, command: isCommand, louder: louder)
    }

    private func finishTypingLive(_ live: LiveTyper, seconds: Double) async {
        let dictation = await live.finish()
        flow.finished()
        updateIcon()
        let text = dictation.text.trimmingCharacters(in: .whitespaces)
        log.notice("Typed \(text.count) characters as you spoke\(dictation.pressEnter ? ", then Return" : "", privacy: .public)")
        if !text.isEmpty {
            var recent = Settings.recent
            recent.add(text)
            Settings.recent = recent
            Settings.count(liveSaid, seconds: live.lostTheEnd ? 0 : seconds)
        }
        if live.gaveUp {
            // Part of it is typed already, so pasting it all would double that part.
            Paster.leave(Tidy.forInsertion(dictation.text, pressEnter: dictation.pressEnter))
            pill.flash("Typing stopped part way. The whole dictation is copied.", seconds: 5)
        } else if live.lostTheEnd {
            pill.flash("Missed the last few words. Say them again?", seconds: 4)
        } else if text.isEmpty && !dictation.pressEnter {
            pill.flash("Didn't catch that. Try again?", seconds: 1.5)
        } else {
            if dictation.pressEnter { Paster.pressReturn() }
            remember(live.typed, returned: dictation.pressEnter)
            if liveLeftOutQuieter { pill.flash(Self.leftOutNote, seconds: 3) } else { pill.hide() }
        }
    }

    // MARK: The last dictation (SPEC.md 2.11, 2.7, 4.2)

    /// Keeps what just went in, and the box it went into, to undo it, rewrite it, or spot
    /// corrections to it over the next couple of minutes.
    /// `returned` is true when Return was pressed after it ("press enter"), so the cursor isn't after it.
    private func remember(_ inserted: String, app: String? = nil, returned: Bool = false) {
        // Said into Vesper's own windows, such as Fix last dictation's: not the dictation to fix or undo.
        guard !inserted.isEmpty, (app ?? dictatingInto) != Bundle.main.bundleIdentifier else { return }
        let last = LastDictation(text: inserted, app: app ?? dictatingInto)
        lastDictation = last
        untouched = !returned
        lastField = nil
        corrections = CorrectionWatch(last)
        correctionCheck?.cancel()
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        correctionCheck = Task { [weak self] in
            let field = await Task.detached { Selection.focusedField(in: pid) }.value
            guard let field, let self, !Task.isCancelled else { return }
            self.lastField = field
            var waited = 0.0
            for look in CorrectionWatch.looks {
                try? await Task.sleep(for: .seconds(look - waited))
                waited = look
                guard !Task.isCancelled else { return }
                await self.lookForCorrections(in: field, offering: look == CorrectionWatch.offersAt)
            }
            // That's long enough: the next dictation may be hours away.
            if !Task.isCancelled { self.lastField = nil }
        }
    }

    /// As the next dictation starts: one last look at the box the last one went into.
    private func checkForCorrections() {
        correctionCheck?.cancel()
        correctionCheck = nil
        guard let field = lastField else { return }
        lastField = nil
        Task { await lookForCorrections(in: field, offering: true, finished: true) }
    }

    /// Reads the box, learns the words put right in it, and offers any others (SPEC.md 4.2).
    private func lookForCorrections(in field: Field, offering: Bool, finished: Bool = false) async {
        guard var watch = corrections else { return }
        // Off the main thread: reading and searching a long box can take a moment.
        let reading = await Task.detached { [watch] in
            field.text().map { watch.read($0, before: field.textBeforeCursor(limit: 50_000)) }
        }.value
        guard let reading, !reading.isEmpty else { return }
        let known = await known()
        // It may have been undone meanwhile, or (when finished) the next dictation is in.
        if !finished, corrections?.dictation != watch.dictation { return }
        let list = Settings.words()
        if let known { learn(watch.learn(reading, finished: finished, known).filter { !list.contains($0.entry) }) }
        let offers = offering ? watch.offers(reading, never: Settings.neverLearnt).filter { !list.contains($0) } : []
        if corrections?.dictation == watch.dictation { corrections = watch }
        guard !offers.isEmpty else { return }
        // Never the words in the log.
        log.notice("Spotted \(offers.count) possible word list fixes")
        offeredFixes = offers
        if flow.phase == .idle, let first = offers.first {
            pill.flash("Spotted a fix: \(first.heard) \u{2192} \(first.written). Add it from the menu.", seconds: 4)
        }
    }

    /// What Vesper knows already: how common words are (the iPhone keyboard's list, which make-app.sh
    /// puts in the app) and the word list. With no list of words, nothing is learnt by itself.
    private func known() async -> DictionaryOffer.Known? {
        if commonWords == nil {
            commonWords = await Task.detached {
                TypingWords(Bundle.main.url(forResource: "words", withExtension: "txt").flatMap { try? Data(contentsOf: $0) } ?? Data())
            }.value
        }
        guard let commonWords, commonWords.count > 0 else { return nil }
        return DictionaryOffer.Known(words: commonWords, own: Settings.words().map(\.written), never: Settings.neverLearnt, isReal: Self.isWord)
    }

    private static func isWord(_ word: String) -> Bool {
        NSSpellChecker.shared.checkSpelling(of: word, startingAt: 0).location == NSNotFound
    }

    /// `say` is false when the pill says something else about it.
    private func learn(_ found: [DictionaryOffer.Found], say: Bool = true) {
        let words = found.map(\.entry)
        guard let last = words.last else { return }
        let slips = found.compactMap(\.replacing)
        removeFromWordList(slips)
        learntWords.removeAll { slips.contains($0.entry) }
        addToWordList(words)
        learntWords = Array((learntWords + words.map { ($0, .now) }).suffix(3))
        log.notice("Learnt \(words.count) words from corrections")
        if say, flow.phase == .idle { pill.flash("Learnt \u{201C}\(last.written)\u{201D}. To undo it, click the Vesper icon in the menu bar.", seconds: 4) }
    }

    /// A word learnt by itself that shouldn't have been: it's taken out, and isn't learnt again.
    @objc private func unlearn(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int, learntWords.indices.contains(index) else { return }
        forget(learntWords[index].entry)
        pill.flash("Forgotten.", seconds: 1.5)
    }

    /// From the menu or the dictionary window's Undo.
    private func forget(_ entry: WordEntry) {
        learntWords.removeAll { $0.entry == entry }
        Settings.neverLearnt.append(entry.written)
        removeFromWordList([entry])
    }

    private func removeFromWordList(_ entries: [WordEntry]) {
        guard !entries.isEmpty else { return }
        if let wordsModel, wordsWindow?.isVisible == true {
            wordsModel.remove(entries)
        } else {
            Settings.saveWords(Settings.words().filter { !entries.contains($0) })
        }
    }

    /// Through the word list's window if it's open, as its own copy would be saved over these.
    private func addToWordList(_ entries: [WordEntry]) {
        if let wordsModel, wordsWindow?.isVisible == true {
            wordsModel.add(entries)
        } else {
            let words = Settings.words()
            Settings.saveWords(words + entries.filter { !words.contains($0) })
        }
    }

    @objc private func addOfferedFix(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int, offeredFixes.indices.contains(index) else { return }
        addToWordList([offeredFixes.remove(at: index)])
        pill.flash("Added to your dictionary.", seconds: 1.5)
    }

    /// A word selected in another app, from the menu (SPEC.md 4.2).
    @objc private func addSelectedWord(_ sender: NSMenuItem) {
        guard let entry = sender.representedObject as? WordEntry else { return }
        addToWordList([entry])
        log.notice("Added a selected word to the dictionary")
        pill.flash("Added \u{201C}\(entry.written)\u{201D} to your dictionary.", seconds: 2)
    }

    @objc private func dismissOfferedFixes() { offeredFixes = [] }

    /// Control-Command-Z or the menu: takes the last dictation out, if the cursor is still
    /// straight after it (SPEC.md 2.11).
    private func undoLast() {
        guard flow.phase == .idle, !undoing else { return }
        guard let last = lastDictation else {
            pill.flash("Nothing to undo.", seconds: 1.5)
            return
        }
        // Only one undo at a time, and only once per dictation.
        undoing = true
        lastDictation = nil
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        Task {
            await Paster.waitForKeysUp()
            let before = await Task.detached { Selection.textBeforeCursor(in: pid, limit: last.text.utf16.count + 20) }.value
            defer { undoing = false }
            guard last.app == app, let count = last.charactersToRemove(before: before) else {
                lastDictation = last
                log.notice("Undo: the cursor isn't after the last dictation")
                pill.flash("Can't undo here: the cursor has moved.", seconds: 2.5)
                return
            }
            Paster.deleteBackward(count)
            lastField = nil
            corrections = nil
            correctionCheck?.cancel()
            log.notice("Undid the last dictation")
        }
    }

    @objc private func undoFromMenu() { undoLast() }

    /// Control-Command-E or the menu: the last dictation in a small window to put right. It works in
    /// any app, as nothing has to be read back from it (SPEC.md 4.2).
    private func openFix() {
        guard flow.phase == .idle, !undoing else { return }
        if fixWindow.isOpen { return fixWindow.show() }
        guard let last = lastDictation else {
            pill.flash("Nothing to fix yet.", seconds: 1.5)
            return
        }
        let front = NSWorkspace.shared.frontmostApplication.flatMap { $0.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : $0 }
        // Before typing in the window, which counts as a key press.
        let untouched = untouched
        log.notice("Fix last dictation opened")
        fixWindow.open(last.words) { [weak self] fixed, stayed in
            Task { await self?.fix(last, as: fixed, backTo: front, untouched: untouched && stayed) }
        }
    }

    @objc private func fixFromMenu() { openFix() }

    /// Learns the words put right, then changes the dictation in the app if the cursor is still
    /// straight after it, or copies the fixed text if not. Where the app's text box can't be read,
    /// the cursor is taken to be after it only if nothing was pressed or clicked since it went in.
    private func fix(_ last: LastDictation, as fixed: String?, backTo front: NSRunningApplication?, untouched: Bool) async {
        // Back to the app the window opened over, whether it was fixed or not.
        if let front {
            front.activate()
            var waited = 0
            while NSWorkspace.shared.frontmostApplication?.processIdentifier != front.processIdentifier, waited < 20 {
                try? await Task.sleep(for: .milliseconds(50))
                waited += 1
            }
        }
        guard let fixed, let text = FixLast.text(last, fixed: fixed) else { return }
        var learnt: [WordEntry] = []
        if let known = await known() {
            let list = Settings.words()
            let found = FixLast.learn(last, fixed: fixed, known).filter { !list.contains($0.entry) }
            learn(found, say: false)
            learnt = found.map(\.entry)
        }
        var recent = Settings.recent
        recent.add(text.trimmingCharacters(in: .whitespaces))
        Settings.recent = recent

        let isStill = lastDictation == last
        var pasted = false
        if isStill, flow.phase == .idle, let front, last.app == front.bundleIdentifier {
            // The box is about to change: the watch on the old words stops, or it would see these fixes again.
            correctionCheck?.cancel()
            correctionCheck = nil
            corrections = nil
            lastField = nil
            await Paster.waitForKeysUp()
            let pid = front.processIdentifier
            let before = await Task.detached { Selection.textBeforeCursor(in: pid, limit: last.text.utf16.count + 20) }.value
            if let count = last.charactersToRemove(before: before) ?? (before == nil && untouched ? last.text.count : nil) {
                Paster.deleteBackward(count)
                pasted = Paster.paste(text)
            }
        }
        if pasted {
            remember(text, app: last.app)
        } else {
            Paster.leave(text)
            // Not watched: the box may still have the old words, which would look like fixes the wrong way round.
            if isStill {
                correctionCheck?.cancel()
                correctionCheck = nil
                corrections = nil
                lastField = nil
                lastDictation = LastDictation(text: text, app: last.app)
            }
        }
        log.notice("Fixed the last dictation (\(pasted ? "changed in the app" : "copied", privacy: .public)), learnt \(learnt.count) words")
        pill.flash(FixLast.message(learnt: learnt.map(\.written), pasted: pasted), seconds: pasted && learnt.isEmpty ? 1.5 : 4)
    }

    // MARK: Names from Contacts (SPEC.md 4.2)

    /// Says each contact's name with the Mac's voice, listens with the speech model, and adds a
    /// fix for each name it writes differently. All on the Mac.
    @objc private func learnNamesFromContacts() {
        guard !learningNames else { return }
        guard loading == .ready else {
            pill.flash("Vesper is still tuning in. Try again in a minute.", seconds: 3)
            return
        }
        learningNames = true
        Task {
            defer { learningNames = false }
            let store = CNContactStore()
            guard (try? await store.requestAccess(for: .contacts)) == true else {
                pill.flash("Vesper isn't allowed to see Contacts. Allow it in System Settings, Privacy & Security, Contacts.", seconds: 5)
                return
            }
            let contacts = await Task.detached { () -> [(given: String, family: String)] in
                var found: [(given: String, family: String)] = []
                let request = CNContactFetchRequest(keysToFetch: [CNContactGivenNameKey as CNKeyDescriptor, CNContactFamilyNameKey as CNKeyDescriptor])
                try? CNContactStore().enumerateContacts(with: request) { contact, _ in found.append((contact.givenName, contact.familyName)) }
                return found
            }.value
            let words = Settings.words()
            let names = NameLearning.names(from: contacts, known: words)
            let allNames = Set(names.map { $0.lowercased() })
            let model = Settings.model
            let british = Settings.british
            log.notice("Learning \(names.count) names from Contacts")
            var added = 0
            var learned: [WordEntry] = []
            for (index, name) in names.enumerated() {
                // A dictation goes first: wait until Vesper is free again.
                while flow.phase != .idle { try? await Task.sleep(for: .milliseconds(500)) }
                // Hebrew alone chosen meanwhile: Parakeet has been put away for its model (SPEC.md 4.14).
                if Settings.languages.hebrewOnly { break }
                if index % 10 == 0 { pill.flash("Learning names from Contacts: \(index) of \(names.count)", seconds: 10) }
                guard let samples = await Task.detached(operation: { Self.spoken(name, british: british) }).value,
                      let heard = try? await transcriber.transcribe(samples, sampleRate: 16_000, model: model) else { continue }
                if let entry = NameLearning.entry(name: name, heard: heard, isWord: Self.isWord, names: allNames), !words.contains(entry) {
                    learned.append(entry)
                    added += 1
                }
            }
            // Read the list again, so anything added meanwhile is kept.
            if added > 0 {
                var latest = Settings.words()
                latest.append(contentsOf: learned.filter { !latest.contains($0) })
                Settings.saveWords(latest)
            }
            log.notice("Added \(added) names from Contacts")
            pill.flash(added == 0 ? "Checked \(names.count) names: Vesper already gets them right."
                       : "Added \(added) names from Contacts. They're in your dictionary.", seconds: 4)
        }
    }

    /// `name` said by the Mac's British or American voice, as 16 kHz samples.
    nonisolated private static func spoken(_ name: String, british: Bool) -> [Float]? {
        let file = FileManager.default.temporaryDirectory.appending(path: "murmur-name-\(UUID().uuidString).aiff")
        defer { try? FileManager.default.removeItem(at: file) }
        let say = Process()
        say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        say.arguments = ["-v", british ? "Daniel" : "Samantha", "-o", file.path, name]
        guard (try? say.run()) != nil else { return nil }
        say.waitUntilExit()
        return try? Transcriber.samples(fromFile: file)
    }

    private func transcribe(_ samples: [Float], sampleRate: Double, command: Bool = false, louder: Louder?) {
        pill.show(.working(loading == .ready ? (command ? "Thinking" : "Writing") : "Tuning in"))
        let model = Settings.model
        let languages = Settings.languages
        // Leaving out quieter voices needs Parakeet's timing of each word: not in Hebrew alone.
        let quiet = Settings.ignoreQuieterVoices && !command && !languages.hebrewOnly
        Task {
            do {
                // Off the main thread: a long recording is millions of samples.
                let audio = if let louder {
                    await Task.detached { Loudness.boosted(samples, maxGain: Loudness.whisperGain, after: louder.after) }.value
                } else {
                    samples
                }
                let raw: String
                var leftOut = false
                if languages.hebrewOnly {
                    raw = try await hebrew.transcribe(audio, sampleRate: sampleRate)
                } else if quiet || (languages.hebrewToo && !command) {
                    // Other people's voices left out (SPEC.md 4.10).
                    let heard = try await transcriber.heard(audio, sampleRate: sampleRate, model: model)
                    let kept = quiet ? QuietVoices.keep(heard.words) : heard.words
                    var said = kept.count == heard.words.count ? heard.text : kept.map(\.text).joined(separator: " ")
                    leftOut = kept.count < heard.words.count
                    if leftOut { log.notice("Left out \(heard.words.count - kept.count) quieter words") }
                    // Hebrew among other languages: what Ultra wasn't sure of, heard again by Hebrew's model (SPEC.md 4.14).
                    if languages.hebrewToo, !command {
                        let rewritten = await hebrew.rewrite(kept, in: audio, sampleRate: sampleRate)
                        if rewritten.count > 0 {
                            said = rewritten.text
                            log.notice("Heard \(rewritten.count) part\(rewritten.count == 1 ? "" : "s", privacy: .public) again with Hebrew's model")
                        } else {
                            // Not ready: one that stopped downloading is tried again.
                            prepareHebrewToo()
                        }
                    }
                    raw = model.withoutFillers(said, among: languages)
                } else {
                    raw = model.withoutFillers(try await transcriber.transcribe(audio, sampleRate: sampleRate, model: model), among: languages)
                }
                unsent = nil
                if languages.hebrewOnly ? Settings.languages.hebrewOnly : isCurrent(model) {
                    loading = .ready
                    listenForWords()
                }
                if Settings.keepRecordings, !command {
                    let heard = raw, folder = Settings.recordingsFolder
                    let name = languages.hebrewOnly ? "hebrew" : model.rawValue
                    Task.detached { Self.keep(samples, sampleRate: sampleRate, model: name, heard: heard, in: folder) }
                }
                if command {
                    await runCommand(raw)
                } else {
                    await deliver(raw, languages: languages, seconds: Double(samples.count) / max(1, sampleRate), leftOutQuieter: leftOut)
                }
            } catch {
                log.error("Transcription failed: \(error.localizedDescription)")
                flow.finished()
                updateIcon()
                if command {
                    // An instruction is short and its selection may have changed: just say it again.
                    pill.flash("Didn't catch that. Try again?", seconds: 4)
                    return
                }
                unsent = (samples, sampleRate, louder)
                pill.flash("Couldn't make that out. Try again?", seconds: 5)
            }
        }
    }

    /// Command Mode: the spoken instruction goes to the on-device AI with the
    /// selected text (or none, to write something new), and the reply replaces it.
    private func runCommand(_ raw: String) async {
        let words = Settings.words()
        let instruction = Tidy.finish(raw, words: words, british: Settings.british)
        guard !instruction.isEmpty else {
            finishCommand(problem: "Didn't catch that. Try again?")
            return
        }
        pill.show(.working("Thinking"))
        var selection = await Selection.read()
        // Nothing selected, and "make that more formal": the last dictation, if the cursor is
        // still straight after it (SPEC.md 2.7).
        var replacingLast = 0
        if selection == nil, LastDictation.isAboutIt(instruction), let last = lastDictation,
           last.app == NSWorkspace.shared.frontmostApplication?.bundleIdentifier {
            let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
            let before = await Task.detached { Selection.textBeforeCursor(in: pid, limit: last.text.utf16.count + 20) }.value
            if let count = last.charactersToRemove(before: before) {
                selection = last.words
                replacingLast = count
            }
        }
        log.notice("Command Mode: \(replacingLast > 0 ? "rewriting the last dictation" : selection == nil ? "writing new text" : "rewriting \(selection!.count) characters", privacy: .public)")
        do {
            let text = try await OnDeviceAI.command(
                instruction, selection: selection, words: words, british: Settings.british, addSpace: selection == nil || replacingLast > 0)
            finishCommand(problem: nil)
            var recent = Settings.recent
            recent.add(text)
            Settings.recent = recent
            await Paster.waitForKeysUp()
            if replacingLast > 0, let last = lastDictation {
                // The cursor may have moved while the AI thought: check again before deleting.
                let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
                let before = await Task.detached { Selection.textBeforeCursor(in: pid, limit: last.text.utf16.count + 20) }.value
                guard last.charactersToRemove(before: before) == replacingLast else {
                    Paster.leave(text)
                    pill.flash("The cursor moved, so the new version is copied. Press ⌘V to paste.", seconds: 4)
                    return
                }
                Paster.deleteBackward(replacingLast)
            }
            if Paster.paste(text) {
                // New text can be undone or rewritten again like a dictation.
                if selection == nil || replacingLast > 0 { remember(text) }
                pill.hide()
            } else {
                pill.flash("Copied. Press ⌘V to paste.", seconds: 4)
            }
        } catch {
            log.error("Command Mode failed")
            finishCommand(problem: OnDeviceAI.message(for: error))
        }
    }

    private func finishCommand(problem: String?) {
        flow.finished()
        updateIcon()
        if let problem { pill.flash(problem, seconds: 4) }
    }

    /// Control-Command-V or the menu: the last dictation, pasted again (SPEC.md 2.8).
    private func pasteAgain() {
        guard Date.now.timeIntervalSince(lastPasteAgain) > 1 else { return }
        lastPasteAgain = .now
        guard let text = Settings.recent.items.first else {
            pill.flash("Nothing to paste yet.", seconds: 1.5)
            return
        }
        Task {
            // Wait for Control and Command to be let go, so they don't mix with the paste.
            await Paster.waitForKeysUp()
            if !Paster.paste(Tidy.forInsertion(text)) { pill.flash("Copied. Press ⌘V to paste.", seconds: 4) }
        }
    }

    /// Said on the pill whenever words were left out, so it's never a mystery (SPEC.md 4.10).
    static let leftOutNote = "Left out a quieter voice (Settings, Ignore quieter voices)."

    /// `languages`: as they were when the recording was read, so the text steps match the model used.
    private func deliver(_ raw: String, languages: SpokenLanguages, seconds: Double, leftOutQuieter: Bool) async {
        let style = Settings.appStyles.style(for: dictatingInto)
        let words = Settings.words()
        let snippets = Settings.snippets
        // "As said" apps get no AI at all (SPEC.md 4.7).
        // Without the keyboard watch, nothing could answer the question.
        // Its cues are English, so not unless English is ticked (SPEC.md 4.14).
        let editsOn = Settings.spokenEdits && style.usesAI && keys.isRunning && languages.hasEnglish
        let fixOn = Settings.fixCorrections && style.usesAI
        let tidyOn = Settings.aiTidy && style.usesAI
        let british = Settings.british
        let triggers = snippets.map(\.trigger)
        let protected = AITidy.protected(snippets: snippets, words: words, british: british)
        let before = textBeforeCursor
        let email = dictatingEmail
        let skipped = DictationNote()
        // The whole dictation, if a spoken edit changed it (SPEC.md 4.13).
        let whole = DictationNote()
        // Set if the answer to one was no.
        let refused = DictationNote()
        let last = Settings.lastLanguage
        // Each part in its own language (SPEC.md 4.14): Apple's model is asked only about those it knows.
        let dictation = await Tidy.dictation(
            raw, words: words, snippets: snippets, british: british, languages: languages, last: last, email: email, style: style,
            before: before,
            edit: { [self] finished in
                // "Delete all that, let's start again" (SPEC.md 4.13), over the whole dictation.
                let edits = editsOn ? await askAboutEdits(in: finished) : (text: finished, refused: false)
                if edits.refused { await refused.set("") }
                guard edits.text != finished else { return nil }
                await whole.set(finished)
                return edits.text
            },
            fix: { text, language in
                // "Monday, no wait, I mean Tuesday": the on-device AI may only take words out (SPEC.md 4.8).
                // Not after a no, which means every word is kept.
                guard fixOn, await refused.text == nil,
                      let fixed = try? await OnDeviceAI.fixSelfCorrection(in: text, keeping: triggers, language: language) else { return nil }
                log.notice("Fixed a self-correction")
                return fixed
            },
            // Punctuation, capitals and small slips; a reply that does more is ignored (SPEC.md 4.11).
            tidy: { text, language, first in
                guard tidyOn, OnDeviceAI.knows(language) else { return nil }
                let started = Date.now
                do {
                    let review = try await OnDeviceAI.tidyReviewed(
                        text, keeping: protected, british: british, before: first ? before : nil, language: language)?.review
                    let tidied = review?.text.flatMap { $0 == text ? nil : $0 }
                    let seconds = String(format: "%.1f", Date.now.timeIntervalSince(started))
                    log.notice("AI tidy-up \(review?.note(for: text) ?? "not asked", privacy: .public) after \(seconds, privacy: .public) s")
                    await skipped.set("")
                    if let tidied, await refused.text != nil, !SpokenEdit.keepsEveryWord(of: text, in: tidied) { return nil }
                    return tidied
                } catch {
                    log.notice("AI tidy-up skipped: \(String(describing: error), privacy: .public)")
                    await skipped.set(AITidy.skipNote(slow: (error as? OnDeviceAI.Problem) == .tooSlow))
                    return nil
                }
            })
        let text = dictation.text
        if languages.list.count > 1, let main = LanguageMix.main(of: LanguageMix.parts(of: raw, among: languages, last: last)) {
            Settings.lastLanguage = main
        }
        flow.finished()
        updateIcon()

        log.notice("Wrote \(text.count) characters\(dictation.pressEnter ? ", then Return" : "", privacy: .public)")
        if let said = await whole.text {
            // Nothing said is ever lost: the dictation as it was goes in Recent, under the one pasted.
            var recent = Settings.recent
            recent.add(Tidy.dictation(
                finished: said, words: words, snippets: snippets, british: british, languages: languages, last: last, email: email,
                style: style, before: before).text)
            Settings.recent = recent
            if text.isEmpty {
                pill.flash("Deleted. It's still in Recent, in the menu.", seconds: 3)
                return
            }
        }
        if text.isEmpty && dictation.pressEnter {
            pill.hide()
            Paster.pressReturn(after: .zero)
            return
        }
        guard !text.isEmpty else {
            pill.flash("Didn't catch that. Try again?", seconds: 1.5)
            return
        }
        var recent = Settings.recent
        recent.add(text)
        Settings.recent = recent
        Settings.count(raw, seconds: seconds)

        let inserted = Tidy.forInsertion(text, after: before, pressEnter: dictation.pressEnter)
        if Paster.paste(inserted) {
            log.notice("Pasted")
            if dictation.pressEnter { Paster.pressReturn() }
            remember(inserted, returned: dictation.pressEnter)
            // Once, when the AI tidy-up was skipped, so a plain dictation isn't a mystery (SPEC.md 4.11).
            // "" means it worked; nil means it wasn't asked (too short, or off), which changes nothing.
            let note = await skipped.text
            if leftOutQuieter {
                pill.flash(Self.leftOutNote, seconds: 3)
            } else if let note, !note.isEmpty, !aiSkippedLastTime { pill.flash(note, seconds: 3) } else { pill.hide() }
            // A skip hidden behind the left-out note wasn't said, so it can still be said next time.
            if let note, note.isEmpty || !leftOutQuieter { aiSkippedLastTime = !note.isEmpty }
        } else {
            log.notice("Not allowed to paste; left on the clipboard")
            pill.flash("Copied. Press ⌘V to paste.", seconds: 4)
        }
    }

    // MARK: Spoken edits (SPEC.md 4.13)

    /// Asks about each instruction in the dictation ("delete all that, let's start again"), and
    /// makes the change if the answer is yes. `refused` if one was a no.
    private func askAboutEdits(in said: String) async -> (text: String, refused: Bool) {
        var text = said
        for _ in 0..<SpokenEdit.mostQuestions {
            // Without Apple Intelligence only the clear ones are spotted.
            guard let proposal = try? await OnDeviceAI.spokenEdit(in: text) else { break }
            guard await ask(proposal.question) else { return (text, true) }
            text = proposal.text
        }
        return (text, false)
    }

    private func ask(_ text: String) async -> Bool {
        playSound("Ping")
        pill.show(.question(text, seconds: SpokenEdit.patience))
        let timeLimit = Task { [weak self] in
            try? await Task.sleep(for: .seconds(SpokenEdit.patience))
            guard !Task.isCancelled else { return }
            self?.answer(.timeUp)
        }
        let yes = await withCheckedContinuation { question = (ProcessInfo.processInfo.systemUptime, $0) }
        timeLimit.cancel()
        // Never the words.
        log.notice("Spoken edit: \(yes ? "yes" : "no", privacy: .public)")
        pill.show(.working("Writing"))
        await Paster.waitForKeysUp()
        return yes
    }

    /// Something that could answer the question on the pill. False if there isn't one.
    @discardableResult
    private func answer(_ event: SpokenEdit.Event) -> Bool {
        guard let question else { return false }
        if let yes = SpokenEdit.answer(to: event, after: ProcessInfo.processInfo.systemUptime - question.asked) {
            self.question = nil
            question.waiting.resume(returning: yes)
        }
        return true
    }

    private func stopWatching() {
        levelTimer?.invalidate()
        levelTimer = nil
        whisperTimer?.invalidate()
        whisperTimer = nil
        limitTask?.cancel()
        limitTask = nil
    }

    /// SPEC.md 2.6: a quarter of the volume while listening.
    private func turnMusicDown() {
        guard Settings.duckMusic, ducked == nil, let device = SystemVolume.outputDevice(),
              let volume = SystemVolume.volume(of: device), volume > 0.01 else { return }
        SystemVolume.set(Ducking.lowered(from: volume), on: device)
        // What the device actually took: some round to their own steps.
        guard let lowered = SystemVolume.volume(of: device) else { return }
        ducked = (volume, lowered, device)
        Settings.duckedVolume = [Double(volume), Double(lowered), Double(device)]
    }

    /// Puts back the device that was turned down, even if the output has changed since.
    private func turnMusicBackUp() {
        guard let ducked else { return }
        self.ducked = nil
        Settings.duckedVolume = nil
        if let current = SystemVolume.volume(of: ducked.device), Ducking.shouldRestore(current: current, lowered: ducked.lowered) {
            SystemVolume.set(ducked.original, on: ducked.device)
        }
    }

    /// Vesper quit or crashed while the volume was down: put it back now.
    private func putVolumeBackAfterCrash() {
        guard let saved = Settings.duckedVolume, saved.count == 3 else { return }
        ducked = (Float(saved[0]), Float(saved[1]), AudioDeviceID(saved[2]))
        turnMusicBackUp()
    }

    private func playSound(_ name: String) {
        guard Settings.sounds, let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.volume = 0.35
        sound.play()
    }

    // MARK: Speech model

    private func loadModel() { loadModel(attempt: 0) }

    /// A load that fails is tried once more (`ModelLoad`): only that try may delete and fetch again
    /// files that won't load, so one bad moment never downloads the model again.
    private func loadModel(attempt: Int) {
        loadNumber += 1
        let number = loadNumber
        loading = .loading
        // One model at a time, as each takes up to 1 GB, unless Hebrew is ticked with other languages.
        if Settings.languages.hebrewOnly {
            Task {
                await transcriber.unload()
                do {
                    try await hebrew.prepare()
                    log.notice("Speech model ready: hebrew")
                    if Settings.languages.hebrewOnly {
                        loading = .ready
                        // Lets go of the small model that listens for dictionary words: English only.
                        listenForWords()
                    }
                } catch is CancellationError {
                    // Let go of for another language, or for Hebrew chosen again, which loads afresh.
                } catch {
                    log.error("Hebrew model failed to load: \(error.localizedDescription)")
                    if Settings.languages.hebrewOnly { loading = .failed }
                }
            }
            return
        }
        let model = Settings.model
        let hebrewToo = Settings.languages.hebrewToo
        Task {
            if !hebrewToo { await hebrew.unload() }
            do {
                try await transcriber.prepare(model, lastTry: ModelLoad.isLastMacTry(attempt))
                log.notice("Speech model ready: \(model.rawValue, privacy: .public)")
                if isCurrent(model), number == loadNumber { loading = .ready }
                if hebrewToo { prepareHebrewToo() }
            } catch {
                log.error("Speech model failed to load: \(error.localizedDescription)")
                guard isCurrent(model), number == loadNumber else { return }
                if ModelLoad.macTriesAgain(after: attempt, cancelled: error is CancellationError) {
                    log.notice("Trying the speech model again")
                    try? await Task.sleep(for: ModelLoad.macRetryWait)
                    if isCurrent(model), number == loadNumber { loadModel(attempt: attempt + 1) }
                    return
                }
                loading = .failed
            }
        }
    }

    /// Hebrew's model is being got ready beside Parakeet's.
    private var preparingHebrew = false

    /// Hebrew among other languages (SPEC.md 4.14): Hebrew's model as well as Parakeet, downloaded
    /// the first time, for the sentences Parakeet couldn't make out. Dictation works meanwhile;
    /// until it's ready, those sentences stay as Parakeet wrote them.
    /// One that stopped (a download cut off, say) is tried again after the next dictation.
    private func prepareHebrewToo() {
        guard Settings.languages.hebrewToo, !preparingHebrew else { return }
        preparingHebrew = true
        Task {
            defer { preparingHebrew = false }
            guard await !hebrew.isReady() else { return }
            do {
                try await hebrew.prepare()
                log.notice("Hebrew model ready, beside Parakeet")
            } catch is CancellationError {
            } catch {
                log.error("Hebrew model failed to load: \(error.localizedDescription)")
            }
        }
    }

    /// Whether `model` is still the one wanted: not once Hebrew alone, which has its own, is chosen.
    private func isCurrent(_ model: SpeechModel) -> Bool { !Settings.languages.hebrewOnly && Settings.model == model }

    /// Tells the speech model which of the word list's words to listen for (SPEC.md 4.2). Not until
    /// it's ready: the small model that listens for them would hold it up.
    private func listenForWords() {
        guard loading == .ready else { return }
        // Only in English alone (SPEC.md 4.14): untried in other languages, and it harmed ordinary English words when unchecked.
        let list = Settings.listensForWords && Settings.languages.only?.isEnglish == true ? Settings.words() : []
        guard list != listenedFor else { return }
        listenedFor = list
        let wanted = ListenFor.words(in: list, isWord: Self.isWord)
        Task {
            if await transcriber.listen(for: wanted) {
                log.notice("Listening for \(wanted.count) words from the word list")
            } else {
                // Tried again at the next dictation.
                if listenedFor == list { listenedFor = nil }
                log.notice("Can't listen for the word list's words yet")
            }
        }
    }

    // MARK: Menu bar

    private func updateIcon() {
        let symbol: String
        switch (flow.phase, loading) {
        case (.recording, _) where flow.paused: symbol = "pause.circle"
        case (.recording, _): symbol = "waveform.circle.fill"
        case (.transcribing, _): symbol = "ellipsis.circle"
        case (.idle, .loading): symbol = "arrow.down.circle"
        case (.idle, .failed): symbol = "exclamationmark.triangle"
        case (.idle, .ready): symbol = "waveform"
        }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Vesper")
        image?.isTemplate = true
        statusItem?.button?.image = image
    }

    private var statusLine: String {
        switch (flow.phase, loading) {
        case (.recording, _) where flow.heldOpen: "Listening. Let go of Fn to finish, Esc to cancel."
        case (.recording, _) where flow.paused: "Paused. Tap Fn to carry on, double-tap to finish."
        case (.recording, _): "Listening. Double-tap Fn to finish, Esc to cancel."
        case (.transcribing, _): "Writing…"
        case (.idle, .loading) where Settings.languages.hebrewOnly && !hebrew.isDownloaded:
            "Downloading the Hebrew model: \(Int(Double(hebrew.downloaded) / Double(HebrewModel.size) * 100))%"
        case (.idle, .ready) where Settings.languages.hebrewToo && !hebrew.isDownloaded:
            "Ready. Downloading the Hebrew model: \(Int(Double(hebrew.downloaded) / Double(HebrewModel.size) * 100))%"
        case (.idle, .loading): "Tuning in. A few minutes the first time."
        case (.idle, .failed): "The download stopped. Check your connection and try again."
        case (.idle, .ready): Settings.holdToTalk ? "Ready. Double-tap or hold Fn to talk." : "Ready. Double-tap Fn to talk."
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        // Items keep the enabled state set here (Paste again is greyed out with nothing to paste).
        menu.autoenablesItems = false

        let status = NSMenuItem(title: statusLine, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        if let figures = Settings.stats?.figures(at: .now), !figures.isEmpty {
            let line = NSMenuItem(title: figures.line, action: nil, keyEquivalent: "")
            line.isEnabled = false
            menu.addItem(line)
        }
        if loading == .failed {
            menu.addItem(item("Try loading the speech model again", #selector(retryLoad)))
        }
        if let version = updates?.waiting {
            menu.addItem(item("Install Vesper \(version)…", #selector(checkForUpdates)))
        }
        for (index, learnt) in learntWords.enumerated() where learnt.at.timeIntervalSinceNow > -60 * 60 {
            let undo = item("Undo learning \u{201C}\(learnt.entry.written)\u{201D}", #selector(unlearn(_:)))
            undo.representedObject = index
            menu.addItem(undo)
        }
        for (index, fix) in offeredFixes.enumerated() {
            let offer = item("Add to your dictionary: \(fix.heard) \u{2192} \(fix.written)", #selector(addOfferedFix(_:)))
            offer.representedObject = index
            menu.addItem(offer)
        }
        if !offeredFixes.isEmpty { menu.addItem(item("Not now", #selector(dismissOfferedFixes))) }
        menu.addItem(item(flow.phase == .recording ? "Stop dictation" : "Start dictation", #selector(toggleFromMenu)))
        if unsent != nil {
            menu.addItem(item("Try the last recording again", #selector(retryUnsent)))
        }
        menu.addItem(.separator())

        if setUpNow.needsYou {
            menu.addItem(item("⚠️ Finish setting up Vesper…", #selector(openSetUp)))
            menu.addItem(.separator())
        }

        let recentMenu = NSMenu()
        let recent = Settings.recent.items.prefix(10)
        if recent.isEmpty {
            let empty = NSMenuItem(title: "Nothing yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            recentMenu.addItem(empty)
        }
        for text in recent {
            let entry = item(text.count > 60 ? String(text.prefix(60)) + "…" : text, #selector(copyRecent(_:)))
            entry.representedObject = text
            recentMenu.addItem(entry)
        }
        let recentItem = NSMenuItem(title: "Recent (click one to copy it)", action: nil, keyEquivalent: "")
        recentItem.submenu = recentMenu
        menu.addItem(recentItem)
        let again = item("Paste last dictation again", #selector(pasteAgainFromMenu), key: "v")
        again.keyEquivalentModifierMask = [.control, .command]
        again.isEnabled = !Settings.recent.items.isEmpty
        menu.addItem(again)
        let undo = item("Undo last dictation", #selector(undoFromMenu), key: "z")
        undo.keyEquivalentModifierMask = [.control, .command]
        undo.isEnabled = lastDictation != nil
        menu.addItem(undo)
        let fix = item("Fix last dictation…", #selector(fixFromMenu), key: "e")
        fix.keyEquivalentModifierMask = [.control, .command]
        fix.isEnabled = lastDictation != nil
        menu.addItem(fix)
        // A word selected in the app in front (SPEC.md 4.2), asked for only as the menu opens.
        if let front = NSWorkspace.shared.frontmostApplication, front.bundleIdentifier != Bundle.main.bundleIdentifier,
           let selected = SelectedWord(Selection.selectedText(in: front.processIdentifier), list: Settings.words()) {
            switch selected {
            case .add(let entry):
                let add = item(selected.title, #selector(addSelectedWord(_:)))
                add.representedObject = entry
                menu.addItem(add)
            case .known:
                let known = NSMenuItem(title: selected.title, action: nil, keyEquivalent: "")
                known.isEnabled = false
                menu.addItem(known)
            }
        }
        menu.addItem(item("Dictionary…", #selector(openWords)))
        let contacts = item(learningNames ? "Learning names from Contacts…" : "Learn names from Contacts…", #selector(learnNamesFromContacts))
        // It listens with Parakeet, which Hebrew alone puts away for its own model (SPEC.md 4.14).
        if Settings.languages.hebrewOnly { englishOnly(contacts, line: DictationLanguage.notInHebrewModel) }
        menu.addItem(contacts)
        menu.addItem(.separator())

        if let front = NSWorkspace.shared.frontmostApplication, let id = front.bundleIdentifier,
           id != Bundle.main.bundleIdentifier {
            // Tone in Messages ▸ Polished, Relaxed and the rest (SPEC.md 4.7): the iPhone's four, each
            // with its symbol and its line in grey, then the Mac's own two below a line.
            let chosen = Settings.appStyles.style(for: id)
            let styles = NSMenu()
            for style in WritingStyle.allCases {
                if style.isMacOnly, style == WritingStyle.allCases.first(where: \.isMacOnly) { styles.addItem(.separator()) }
                let entry = item(style.name, #selector(chooseStyle(_:)), on: style == chosen)
                entry.subtitle = style.line
                entry.image = NSImage(systemSymbolName: style.symbol, accessibilityDescription: nil)
                entry.representedObject = [id, style.rawValue]
                styles.addItem(entry)
            }
            let styleItem = NSMenuItem(title: "Tone in \(front.localizedName ?? "this app"): \(chosen.name)", action: nil, keyEquivalent: "")
            styleItem.submenu = styles
            menu.addItem(styleItem)
        }
        menu.addItem(microphoneMenu())
        menu.addItem(settingsMenu())
        menu.addItem(.separator())
        menu.addItem(item("Send feedback…", #selector(sendFeedback)))
        if updates?.isOn == true {
            menu.addItem(item("Check for updates…", #selector(checkForUpdates)))
        }
        menu.addItem(item("Quit Vesper", #selector(quit), key: "q"))
    }

    /// Automatic, then each microphone the Mac has (SPEC.md 3.3).
    private func microphoneMenu() -> NSMenuItem {
        let submenu = NSMenu()
        let chosen = Settings.microphoneUID
        let mics = Microphones.all()
        let automatic = item("Automatic", #selector(chooseMicrophone(_:)), on: chosen == nil || !mics.contains { $0.uid == chosen })
        submenu.addItem(automatic)
        let hint = NSMenuItem(title: "The Mac's own choice; another mic when the lid is shut", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        submenu.addItem(hint)
        submenu.addItem(.separator())
        for mic in mics {
            let entry = item(mic.name, #selector(chooseMicrophone(_:)), on: mic.uid == chosen)
            entry.representedObject = mic.uid
            submenu.addItem(entry)
        }
        let menuItem = NSMenuItem(title: "Microphone", action: nil, keyEquivalent: "")
        menuItem.submenu = submenu
        return menuItem
    }

    /// Which speech model (SPEC.md 3.1).
    /// The same words as the iPhone's "Tidy speech" switch, with the Mac's two other choices.
    private static let speechChoices: [(SpeechModel, String, String)] = [
        (.tidy, "Tidy speech", "Cuts the ums and ers"),
        (.ultra, "Ultra", "Fewer mistakes. A 600 MB download"),
        (.exact, "Word for word", "Every word, ums and all"),
    ]

    private func speechModelMenu() -> NSMenuItem {
        let submenu = NSMenu()
        for (model, title, line) in Self.speechChoices {
            let entry = item(title, #selector(chooseSpeechModel(_:)), on: Settings.model == model, line: line)
            entry.representedObject = model.rawValue
            // Anything but English alone uses Ultra, and Hebrew alone its own model (SPEC.md 4.14).
            if Settings.languages.hebrewOnly {
                englishOnly(entry, line: "Hebrew has its own model")
            } else if Settings.languages.needsUltra, model != .ultra {
                englishOnly(entry)
            }
            submenu.addItem(entry)
        }
        let menuItem = NSMenuItem(title: "Speech", action: nil, keyEquivalent: "")
        menuItem.submenu = submenu
        return menuItem
    }

    /// The languages you speak (SPEC.md 4.14): UK or US English (4.1), then the others by their own
    /// names, each ticked or not. Vesper finds which of them each sentence is in.
    private func languageMenu() -> NSMenuItem {
        let submenu = NSMenu()
        let languages = Settings.languages
        for (british, line) in [(true, "colour, 30 November 2026"), (false, "color, November 30, 2026")] {
            let entry = item(
                DictationLanguage.english.title(british: british), #selector(chooseLanguage(_:)),
                on: languages.hasEnglish && Settings.british == british, line: line)
            entry.representedObject = DictationLanguage.choice(.english, british: british)
            submenu.addItem(entry)
        }
        submenu.addItem(.separator())
        submenu.addItem(.sectionHeader(title: DictationLanguage.othersLine))
        for other in DictationLanguage.others {
            let entry = item(other.name, #selector(chooseLanguage(_:)), on: languages.contains(other), line: other.inEnglish)
            entry.representedObject = other.id
            submenu.addItem(entry)
        }
        let menuItem = NSMenuItem(title: "Language: \(languages.title(british: Settings.british))", action: nil, keyEquivalent: "")
        menuItem.submenu = submenu
        return menuItem
    }

    /// Greyed out and unticked, with "Only in English" under it (SPEC.md 4.14). The choice itself is kept.
    private func englishOnly(_ entry: NSMenuItem, line: String = DictationLanguage.englishOnly) {
        entry.action = nil
        entry.isEnabled = false
        entry.state = .off
        entry.subtitle = line
    }

    /// A setting that doesn't work in every language: as `item`, but greyed out with `why` under it
    /// when `works` is false for the languages ticked (SPEC.md 4.14).
    private func languageItem(
        _ title: String, _ action: Selector, on: Bool, line: String, works: Bool, why: String = DictationLanguage.englishOnly
    ) -> NSMenuItem {
        let entry = item(title, action, on: on, line: line)
        if !works { englishOnly(entry, line: why) }
        return entry
    }

    /// Whisper mode (SPEC.md 3.4): Automatic, Always or Off.
    private func whisperMenu() -> NSMenuItem {
        let submenu = NSMenu()
        for mode in WhisperMode.allCases {
            let entry = item(mode.name, #selector(chooseWhisper(_:)), on: Settings.whisper == mode, line: mode.line)
            entry.representedObject = mode.rawValue
            submenu.addItem(entry)
        }
        let menuItem = NSMenuItem(title: "Whisper mode", action: nil, keyEquivalent: "")
        menuItem.submenu = submenu
        return menuItem
    }

    private func settingsMenu() -> NSMenuItem {
        let submenu = NSMenu()
        // Apple's model can be missing for a while, such as after a macOS update (SPEC.md 4.11).
        let waiting = Settings.aiTidy && !OnDeviceAI.isAvailable
        // Each with a line in grey, in the same words as the iPhone's Settings where it has the same switch.
        let languages = Settings.languages
        submenu.addItem(languageItem("AI tidy-up", #selector(toggleAITidy), on: Settings.aiTidy,
                             line: waiting ? "Waiting for Apple Intelligence" : "Punctuation and small slips, fixed by Apple Intelligence",
                             works: languages.anyTidiedByAI, why: DictationLanguage.notKnownToAI))
        let typeAsISpeak = item("Type as I speak", #selector(toggleTypeAsISpeak), on: Settings.typeAsISpeak, line: "Words appear as you talk. Turns AI tidy-up off")
        if !languages.typesAsYouSpeak { englishOnly(typeAsISpeak, line: DictationLanguage.notInHebrew) }
        submenu.addItem(typeAsISpeak)
        submenu.addItem(item("Lay out emails", #selector(toggleLayOutEmails), on: Settings.layOutEmails, line: "Greeting, paragraphs and sign-off, each on its own line"))
        let quieter = item("Ignore quieter voices", #selector(toggleIgnoreQuieterVoices), on: Settings.ignoreQuieterVoices, line: "Leaves out people talking nearby")
        // It needs Parakeet's timing of each word, which Hebrew's model doesn't give (SPEC.md 4.14).
        if languages.hebrewOnly { englishOnly(quieter, line: DictationLanguage.notInHebrewModel) }
        submenu.addItem(quieter)
        submenu.addItem(speechModelMenu())
        submenu.addItem(languageMenu())
        submenu.addItem(languageItem("Listen for your dictionary words", #selector(toggleListensForWords), on: Settings.listensForWords,
                             line: "Gets your names right more often. A 98 MB download", works: languages.only?.isEnglish == true,
                             why: DictationLanguage.englishAloneOnly))
        submenu.addItem(languageItem("Fix \u{201C}no wait, I mean\u{201D}", #selector(toggleFixCorrections), on: Settings.fixCorrections,
                             line: "Keeps only what you meant, with Apple Intelligence", works: languages.anyTidiedByAI,
                             why: DictationLanguage.notKnownToAI))
        submenu.addItem(languageItem("Spoken edits", #selector(toggleSpokenEdits), on: Settings.spokenEdits,
                             line: "Say \u{201C}delete that, start again\u{201D}. Vesper asks first", works: languages.hasEnglish))
        submenu.addItem(whisperMenu())
        submenu.addItem(item("Keep recordings for testing", #selector(toggleKeepRecordings), on: Settings.keepRecordings, line: "For 7 days, on this Mac only"))
        submenu.addItem(.separator())
        submenu.addItem(item("Hold Fn to talk", #selector(toggleHoldToTalk), on: Settings.holdToTalk))
        submenu.addItem(item("Command Mode: hold Fn and Control", #selector(toggleCommandMode), on: Settings.commandMode))
        submenu.addItem(item("Turn music down while listening", #selector(toggleDuckMusic), on: Settings.duckMusic))
        submenu.addItem(item("Sounds", #selector(toggleSounds), on: Settings.sounds, line: "A soft chime as it starts and stops"))
        submenu.addItem(item("Open at login", #selector(toggleOpenAtLogin), on: SMAppService.mainApp.status == .enabled))
        if let updates, updates.isOn {
            submenu.addItem(item("Check for updates automatically", #selector(toggleAutomaticUpdates), on: updates.checksAutomatically))
        }
        let menuItem = NSMenuItem(title: "Settings", action: nil, keyEquivalent: "")
        menuItem.submenu = submenu
        return menuItem
    }

    /// A menu item; `line` shows under the title in smaller grey text.
    private func item(_ title: String, _ action: Selector, on: Bool? = nil, key: String = "", line: String? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        if let on { item.state = on ? .on : .off }
        if let line { item.subtitle = line }
        return item
    }

    @objc private func toggleFromMenu() { toggle() }

    @objc private func retryLoad() { loadModel() }

    @objc private func retryUnsent() {
        guard let unsent, flow.retry() else { return }
        updateIcon()
        transcribe(unsent.samples, sampleRate: unsent.sampleRate, louder: unsent.louder)
    }

    @objc private func checkForUpdates() { updates?.checkNow() }

    /// Vesper's feedback form in the browser, with what helps put a problem right filled in
    /// (SPEC.md 10.3). The details are in the form's link; Vesper's maker sees them only if the
    /// person sends the form.
    @objc private func sendFeedback() {
        let info = Bundle.main.infoDictionary
        let system = ProcessInfo.processInfo.operatingSystemVersion
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var machine = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.model", &machine, &size, nil, 0)
        let details = Feedback.details(
            app: Feedback.version(info?["CFBundleShortVersionString"] as? String, build: info?["CFBundleVersion"] as? String),
            system: "macOS", version: "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)",
            model: Feedback.model(machine), ai: OnDeviceAI.state,
            speech: "\(Self.speechChoices.first { $0.0 == Settings.model }?.1 ?? "?") (\(Settings.model.rawValue))",
            aiTidy: Settings.aiTidy && Settings.languages.anyTidiedByAI, british: Settings.british, languages: Settings.languages)
        guard let link = Feedback.link(details) else { return pill.flash("Send feedback isn't ready in this version", seconds: 4) }
        if !NSWorkspace.shared.open(link) { pill.flash("Couldn't open your web browser", seconds: 4) }
    }

    @objc private func toggleAutomaticUpdates() {
        guard let updates else { return }
        updates.checksAutomatically.toggle()
    }

    @objc private func copyRecent(_ sender: NSMenuItem) {
        guard let text = sender.representedObject as? String else { return }
        Paster.copy(text)
        pill.flash("Copied", seconds: 1.2)
    }

    /// The dictionary window: the word list and snippets (SPEC.md 4.2 and 4.5), read fresh each time it opens.
    @objc private func openWords() {
        let model = WordsModel(
            words: Settings.words(), snippets: Settings.snippets, recent: { Settings.recent.items },
            saveWords: { Settings.saveWords($0) }, saveSnippets: { Settings.snippets = $0 })
        wordsModel = model
        let learnt = learntWords.filter { $0.at.timeIntervalSinceNow > -60 * 60 }.map(\.entry)
        let view = WordsView(model: model, learnt: learnt) { [weak self] entry in self?.forget(entry) }
        let content = NSHostingController(rootView: view.frame(minWidth: 520, idealWidth: 580, minHeight: 520, idealHeight: 640))
        if let window = wordsWindow {
            window.contentViewController = content
        } else {
            let window = NSWindow(contentViewController: content)
            window.title = "Dictionary"
            // The sunset runs up behind the window's buttons.
            window.styleMask.insert(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 580, height: 640))
            window.center()
            wordsWindow = window
        }
        NSApp.activate()
        wordsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func chooseStyle(_ sender: NSMenuItem) {
        guard let pair = sender.representedObject as? [String], pair.count == 2,
              let style = WritingStyle(saved: pair[1]) else { return }
        var styles = Settings.appStyles
        styles.set(style, for: pair[0])
        Settings.appStyles = styles
    }

    @objc private func toggleHoldToTalk() {
        Settings.holdToTalk.toggle()
        keys.holdToTalk = Settings.holdToTalk
    }

    @objc private func toggleDuckMusic() { Settings.duckMusic.toggle() }

    @objc private func toggleFixCorrections() { Settings.fixCorrections.toggle() }

    @objc private func toggleSpokenEdits() { Settings.spokenEdits.toggle() }

    @objc private func toggleListensForWords() {
        Settings.listensForWords.toggle()
        listenForWords()
    }

    @objc private func chooseWhisper(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = WhisperMode(rawValue: raw) else { return }
        Settings.whisper = mode
    }

    @objc private func toggleKeepRecordings() {
        Settings.keepRecordings.toggle()
        // Turning it off deletes what was kept.
        if !Settings.keepRecordings { try? FileManager.default.removeItem(at: Settings.recordingsFolder) }
    }

    /// Saves a recording for testing, if that's on (SPEC.md 3.5), and deletes old ones. Off the
    /// main thread. Not Command Mode instructions.
    nonisolated private static func keep(_ samples: [Float], sampleRate: Double, model: String, heard: String, in folder: URL) {
        KeptRecordings.save(samples, sampleRate: sampleRate, model: model, heard: heard, in: folder)
    }
    @objc private func toggleTypeAsISpeak() { Settings.typeAsISpeak.toggle() }
    @objc private func toggleAITidy() { Settings.aiTidy.toggle() }
    @objc private func toggleLayOutEmails() { Settings.layOutEmails.toggle() }
    @objc private func toggleIgnoreQuieterVoices() { Settings.ignoreQuieterVoices.toggle() }

    @objc private func toggleCommandMode() {
        Settings.commandMode.toggle()
        keys.commandMode = Settings.commandMode
    }

    @objc private func chooseMicrophone(_ sender: NSMenuItem) {
        Settings.microphoneUID = sender.representedObject as? String
    }

    @objc private func pasteAgainFromMenu() { pasteAgain() }

    @objc private func chooseSpeechModel(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let model = SpeechModel(rawValue: raw), model != Settings.model else { return }
        // A new download mustn't leave the Mac short of space: below 10 GB macOS removes
        // Apple Intelligence's model (seen 17 Nov 2026).
        if !model.isDownloaded, let free = Self.freeSpace(), free < 11_000_000_000 {
            pill.flash("Not enough free space to download it. Free up a few GB first.", seconds: 5)
            return
        }
        Settings.model = model
        loadModel()
    }

    private static func freeSpace() -> Int64? {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        return try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
    }

    @objc private func chooseLanguage(_ sender: NSMenuItem) {
        guard let choice = sender.representedObject as? String else { return }
        let (languages, british) = Settings.languages.choosing(choice, british: Settings.british)
        let model = Settings.chosenModel.used(for: languages)
        // The same check as choosing the model itself (SPEC.md 3.1), and for Hebrew's own model.
        let download = (languages.contains(.hebrew) && !hebrew.isDownloaded) || (model != Settings.model && !model.isDownloaded)
        if download, languages != Settings.languages, let free = Self.freeSpace(), free < 11_000_000_000 {
            pill.flash("Not enough free space to download it. Free up a few GB first.", seconds: 5)
            return
        }
        Settings.british = british
        let before = (Settings.model, Settings.languages.hebrewOnly, Settings.languages.hebrewToo)
        Settings.languages = languages
        if (Settings.model, languages.hebrewOnly, languages.hebrewToo) != before { loadModel() } else { listenForWords() }
    }

    @objc private func toggleSounds() { Settings.sounds.toggle() }

    @objc private func toggleOpenAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            pill.flash("Couldn't change Open at Login.", seconds: 3)
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    /// The first time Vesper runs from Applications it adds itself to Open at Login.
    /// After that the menu's tick is the user's choice.
    private func turnOnOpenAtLoginOnce() {
        guard Bundle.main.bundlePath.hasPrefix("/Applications/") else { return }
        // Murmur became Vesper (a new app name and place) on 30 Nov 2026: if it opened at
        // login before, sign it up again once from where it is now.
        if !Settings.loginItemRenamed {
            Settings.loginItemRenamed = true
            if SMAppService.mainApp.status == .enabled {
                try? SMAppService.mainApp.unregister()
                try? SMAppService.mainApp.register()
            }
        }
        guard !Settings.setUpLoginItem else { return }
        Settings.setUpLoginItem = true
        try? SMAppService.mainApp.register()
    }
}

/// A note made while a dictation is being written: why the AI tidy-up was skipped (SPEC.md
/// 4.11), or what was said before a spoken edit (4.13).
actor DictationNote {
    var text: String?
    func set(_ value: String?) { text = value }
}
