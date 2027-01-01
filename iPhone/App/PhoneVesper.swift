import AVFoundation
import VesperCore
import VesperSpeech
import VesperUI
import Observation
import UIKit
import os

let log = Logger(subsystem: "com.judelewis.vesper", category: "iphone")

/// Everything the Vesper app does: loads the model, runs keyboard sessions,
/// answers the keyboard, and records from its own Talk button. The rules it
/// follows live in VesperCore (DictationFlow, PhoneSession, KeyboardLink).
@MainActor
@Observable
final class PhoneVesper {
    // What the screen shows.
    var phase: DictationPhase { flow.phase }
    var sessionOn: Bool { session.isOn }
    /// 0 while the model gets ready (no number is shown: the speech library's own jumps back); nil once it's ready.
    private(set) var preparing: Int? = 0 {
        // The phone mustn't lock mid-way: getting ready can take minutes after an update.
        didSet { keepScreenOn() }
    }
    /// Whether you can talk now, even if the model is still getting ready: the recording waits for it
    /// (SPEC.md 9.1, 31 Dec 2026).
    var canTalk: Bool {
        AppGettingReady.canTalk(
            ready: preparing == nil, downloadedAtStart: downloadedAtStart, hasStandIn: !languages.hebrewOnly,
            retried: waitRetried, problem: modelProblem != nil)
    }
    /// Whether the model's files were all here when this wait began, with no other model still loading,
    /// which this one would wait for.
    private var downloadedAtStart = false
    /// Loads not finished yet, one since replaced by another model's among them.
    @ObservationIgnored private var loadsUnderWay = 0
    /// When getting ready started, for the timer on screen.
    private(set) var preparingSince: Date?
    /// What getting ready is doing: downloading, counted from the files, or getting ready for the chip.
    private(set) var readyStage: AppGettingReady.Stage = .gettingReady
    /// Set while a download that stopped waits to be tried again.
    private(set) var downloadRetrying = false
    /// The getting-ready card (SPEC.md 9.1): its bar, steps and time left, each second; nil for a
    /// wait too short for a card.
    private(set) var waitCard: ReadyWait.Card?
    /// Whether this wait has had a download in it, for the card's steps.
    @ObservationIgnored private var waitDownloads = false
    @ObservationIgnored private var downloadSpeed = DownloadSpeed()
    /// When tuning in began: the download done, or the wait begun with nothing to download.
    @ObservationIgnored private var tuningSince: Date?
    /// Whether this wait needed another try, so its time isn't kept as the time tuning in takes.
    private var waitRetried = false
    /// Whether the Neural Engine's copy is ready, not only the main processor's (SPEC.md 9.1).
    @ObservationIgnored private var neuralEngineReady = false
    private(set) var modelProblem: String?
    private(set) var micProblem: String?
    /// When a dictation that didn't come through was kept, for Try again (SPEC.md 9.1); nil if none.
    private(set) var unsentAt: Date?
    /// Set while it's being tried again.
    private(set) var retrying = false
    /// The app's own folder, not the shared one: the keyboard never needs it.
    @ObservationIgnored private let unsentFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appending(path: "Unsent", directoryHint: .isDirectory)
    /// The last dictation from the app's own Talk button.
    private(set) var lastText: String?
    private(set) var note: String?
    /// Set when the keyboard opened the app, to show how to go back.
    var openedFromKeyboard = false
    /// Goes up each time the keyboard opens the app, whether or not the microphone could be turned on.
    private(set) var timesOpenedByKeyboard = 0

    /// The voice, for Home's sky.
    var sound: SoundTail { mic.sound }
    /// How dictations are written (SPEC.md 4.7), here and on the keyboard, which can change it too.
    var tone: Tone { didSet { if tone != oldValue { store?.save(tone) } } }
    /// Words added on the keyboard, and when, so the dictionary can say so (SPEC.md 4.2).
    private var addedOnKeyboard: [String: Date]

    private(set) var recent: RecentList
    /// How much has been dictated (SPEC.md 6.4), as of when the app was last opened or written with.
    private(set) var figures: [Stats.Figure] = []
    var tidy: Bool { didSet { defaults.set(tidy, forKey: "tidy"); loadModel() } }
    var british: Bool { didSet { defaults.set(british, forKey: "british"); tellKeyboard() } }
    /// The languages you speak (SPEC.md 4.14): Vesper finds which of them each sentence is in.
    /// Anything but English alone uses Ultra, whatever Tidy speech says, and Hebrew alone its own model.
    var languages: SpokenLanguages {
        didSet {
            guard languages != oldValue else { return }
            defaults.set(languages.saved, forKey: "languages")
            trace("languages: \(languages.saved)")
            // Again after a problem too: Ultra may have failed in another language, where English can use the model from before.
            if model(for: oldValue) != model || oldValue.hebrewOnly != languages.hebrewOnly || modelProblem != nil {
                loadModel()
            } else if languages.hebrewToo != oldValue.hebrewToo {
                hebrewBeside = HebrewBeside()
                if languages.hebrewToo { prepareHebrewToo() } else { Task { await hebrew.unload() } }
                listenForWords()
            } else {
                listenForWords()
            }
            tellKeyboard()
            publish()
        }
    }
    /// The main language of the last dictation in more than one, for a short one next (SPEC.md 4.14).
    private var lastLanguage: DictationLanguage? {
        get { defaults.string(forKey: "lastLanguage").flatMap(DictationLanguage.init(code:)) }
        set { defaults.set(newValue?.id, forKey: "lastLanguage") }
    }
    /// How much of Hebrew's model has downloaded, 0 to 100, while it downloads beside Parakeet's.
    private(set) var hebrewPercent: Int?
    @ObservationIgnored private var preparingHebrew = false
    /// How often a memory warning has let go of it since Vesper opened (SPEC.md 4.14).
    @ObservationIgnored private var hebrewBeside = HebrewBeside()
    /// As listening starts and stops (SPEC.md 9.2).
    var sounds: Bool { didSet { defaults.set(sounds, forKey: "sounds"); publish() } }
    /// How long the microphone stays ready after the last dictation (SPEC.md 9.3). A change
    /// counts from the last dictation, so a shorter one can end the session at the next heartbeat.
    var micReady: MicReady {
        didSet {
            guard micReady != oldValue else { return }
            defaults.set(micReady.rawValue, forKey: "micReady")
            session.keepFor = micReady.limit
            trace("microphone ready for: \(micReady.rawValue)")
            publish()
        }
    }
    /// Autocorrect and word suggestions on the keyboard (SPEC.md 9.2).
    var autocorrect: Bool { didSet { defaults.set(autocorrect, forKey: "autocorrect"); tellKeyboard() } }
    /// A tap you can feel on each key (SPEC.md 9.2), off to start with.
    var keyTaps: Bool { didSet { defaults.set(keyTaps, forKey: "keyTaps"); tellKeyboard() } }
    /// "Monday, no wait, I mean Tuesday" becomes "Tuesday" (SPEC.md 4.8).
    var fixCorrections: Bool { didSet { defaults.set(fixCorrections, forKey: "fixCorrections"); tellKeyboard() } }
    /// "Delete all that, let's start again", asked about before anything changes (SPEC.md 4.13).
    var spokenEdits: Bool { didSet { defaults.set(spokenEdits, forKey: "spokenEdits") } }
    /// A spoken edit from the app's own Talk, waiting for Yes or No on Home (SPEC.md 4.13).
    private(set) var editQuestion: EditQuestion?
    /// Whisper mode (SPEC.md 3.4): quiet recordings made louder before the model hears them, once
    /// a whisper's heard, always or never. Until 14 Dec 2026 a switch ("whisper"); on carries over as Always.
    var whisperMode: WhisperMode {
        didSet {
            defaults.set(whisperMode.rawValue, forKey: "whisperMode")
            // A new choice starts the session's Whisper afresh, so it counts straight away.
            if whisperMode != oldValue { forgetWhisper() }
            tellKeyboard()
            publish()
        }
    }
    /// The dictionary's words listened for by their sound (SPEC.md 4.2).
    var listensForWords: Bool { didSet { defaults.set(listensForWords, forKey: "listensForWords"); listenForWords() } }
    /// Keep recordings for testing (SPEC.md 3.5): when it was turned on, as it turns itself off after 7 days.
    private var keepRecordingsSince: Date? { didSet { defaults.set(keepRecordingsSince, forKey: "keepRecordingsSince") } }
    var keepRecordings: Bool {
        get { KeptRecordings.isOn(since: keepRecordingsSince) }
        set {
            keepRecordingsSince = newValue ? .now : nil
            // Turned off by hand: they all go, as on the Mac.
            if !newValue, let folder = recordingsFolder { try? FileManager.default.removeItem(at: folder) }
        }
    }
    /// In the shared folder, so the Mac can copy them off a test build's iPhone.
    private var recordingsFolder: URL? { store?.folder.appending(path: "Recordings", directoryHint: .isDirectory) }
    /// The AI tidy-up (SPEC.md 4.11) or Type as I speak on the keyboard (9.4): ticking one unticks the other.
    var aiTidy: Bool {
        get { mode.aiTidy }
        set { mode.setAITidy(newValue); saveMode() }
    }
    var typeAsISpeak: Bool {
        get { mode.typeAsISpeak }
        set { mode.setTypeAsISpeak(newValue); saveMode() }
    }
    private var mode: WritingMode
    /// The word list and snippets screens.
    @ObservationIgnored private(set) lazy var words = WordsModel(
        words: WordList.parse(defaults.string(forKey: "words") ?? WordList.template),
        snippets: Snippets.decode(defaults.data(forKey: "snippets")),
        recent: { [weak self] in self?.recent.items ?? [] },
        saveWords: { [weak self] in
            self?.defaults.set(WordList.text(for: $0), forKey: "words")
            self?.tellKeyboard()
            self?.listenForWords()
        },
        saveSnippets: { [weak self] in self?.defaults.set(Snippets.encode($0), forKey: "snippets"); self?.tellKeyboard() })

    private let defaults = UserDefaults.standard
    private let transcriber = Transcriber(standInFirst: true)
    private let mic = SessionMic(soundFile: Shared.store.flatMap { SoundFile(in: $0.folder, writing: true) })
    private let store = Shared.store
    @ObservationIgnored private let island = Island()
    /// When the recording being made began.
    @ObservationIgnored private var recordingSince: Date?
    private var flow = DictationFlow() { didSet { keepScreenOn() } }
    private var session = PhoneSession()
    /// The recording being made: the keyboard's start request, or 0 for the app's own.
    private var recording = 0
    private var lastRequest = 0
    private var result: PhoneResult?
    /// The app's Talk button turned the microphone on just for one dictation.
    private var endAfterDictation = false
    /// The tone for the recording being made: the one it started with, until it ends.
    private var recordingTone = Tone.polished
    /// Command Mode (SPEC.md 9.7): this recording is an instruction for Apple
    /// Intelligence about `selection` (nil when nothing was selected).
    private var command = false
    private var selection: String?
    /// The text before the cursor when the keyboard's Talk was tapped (SPEC.md 4.12).
    private var before: String?
    /// Type as I speak (SPEC.md 9.4): the words heard so far, and the reading every second.
    private var live = LiveTranscript()
    private var liveText: LiveText?
    /// The last few words said, for the keyboard to show while it listens (SPEC.md 9.2).
    @ObservationIgnored private var heardWords: String?
    @ObservationIgnored private var liveLoop: Task<Void, Never>?
    /// A faster finish (SPEC.md 4.11): the AI's part done while you're still talking.
    @ObservationIgnored private var ahead: (reader: ReadAhead, model: SpeechModel)?
    /// Apple Intelligence (SPEC.md 9.1): checked when the app opens, comes back on screen
    /// and with the heartbeat, not every publish.
    private(set) var aiState = OnDeviceAI.state
    private var aiAvailable: Bool { aiState == .on }
    /// Only the newest model load may say the model is ready.
    private var loadNumber = 0
    @ObservationIgnored private var heartbeat: Timer?
    @ObservationIgnored private var longestRecording: Timer?

    private var model: SpeechModel { model(for: languages) }
    private func model(for languages: SpokenLanguages) -> SpeechModel {
        (tidy ? (usingOldModel ? SpeechModel.tidy : .ultra) : .exact).used(for: languages)
    }
    /// Ultra couldn't be downloaded after an update, so the model from before it is used for now.
    @ObservationIgnored private var usingOldModel = false
    /// Hebrew's own model (SPEC.md 4.14), downloaded only once Hebrew is ticked. Never the keyboard's.
    @ObservationIgnored private let hebrew = HebrewTranscriber(models: URL.applicationSupportDirectory)
    /// The size of the download, for the getting-ready card.
    var downloadMegabytes: Int { languages.hebrewOnly ? Int(HebrewModel.size / 1_000_000 / 100 * 100) : 600 }

    /// Vesper had been opened before this version, or before the first run was finished.
    @ObservationIgnored let usedBefore: Bool
    /// The first run's whisper (SPEC.md 9.5), whatever the setting.
    @ObservationIgnored var practisingWhisper = false
    /// Whisper mode's Automatic: the whisper check for the recording being made (or just made),
    /// how many samples of it it has heard, and the loop that gives it more twice a second.
    @ObservationIgnored private var whisperEar: WhisperEar?
    @ObservationIgnored private var whisperHeard = 0
    @ObservationIgnored private var whisperLoop: Task<Void, Never>?
    /// Whisper on or off for this session (SPEC.md 3.4), as the keyboard's Whisper button shows,
    /// and when Automatic turned it on, for "Heard you whisper".
    @ObservationIgnored private var whisper = WhisperSession()
    @ObservationIgnored private var whisperHeardAt: Date?
    /// The samples at the start that can hold the start sound, heard by the microphone: left out
    /// when judging a whisper and how loud it is (SPEC.md 3.4).
    @ObservationIgnored private var startSound = 0
    /// When the keyboard last came up.
    var keyboardOpened: Date? { store?.keyboardOpened() }

    init() {
        let saved = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) } ?? [:]
        usedBefore = ["british", "recent", "words"].contains { saved[$0] != nil }
        // Saved the first time the app opens (SPEC.md 4.1): a copy from before the English
        // choice existed keeps UK English, and a new one goes by the region.
        if defaults.object(forKey: "british") == nil, let id = Bundle.main.bundleIdentifier {
            let usedBefore = defaults.persistentDomain(forName: id)?.isEmpty == false
            defaults.set(English.startingChoice(region: Locale.current.region?.identifier, usedBefore: usedBefore), forKey: "british")
        }
        defaults.register(defaults: [
            // UK or US English (SPEC.md 4.1): from the phone's region until chosen.
            "tidy": true, "british": English.britishByDefault(region: Locale.current.region?.identifier), "fixCorrections": true, "whisper": false, "words": WordList.template,
            "aiTidy": true, "typeAsISpeak": false, "autocorrect": true, "keyTaps": false, "sounds": true, "listensForWords": true,
            "spokenEdits": true,
        ])
        mode = WritingMode(aiTidy: defaults.bool(forKey: "aiTidy"), typeAsISpeak: defaults.bool(forKey: "typeAsISpeak"))
        tidy = defaults.bool(forKey: "tidy")
        british = defaults.bool(forKey: "british")
        // One language chosen before 1.3 is ticked on its own.
        languages = SpokenLanguages(saved: defaults.string(forKey: "languages") ?? defaults.string(forKey: "language"))
        autocorrect = defaults.bool(forKey: "autocorrect")
        keyTaps = defaults.bool(forKey: "keyTaps")
        sounds = defaults.bool(forKey: "sounds")
        let ready = MicReady(saved: defaults.string(forKey: "micReady"))
        micReady = ready
        session = PhoneSession(keepFor: ready.limit)
        fixCorrections = defaults.bool(forKey: "fixCorrections")
        spokenEdits = defaults.bool(forKey: "spokenEdits")
        whisperMode = WhisperMode.saved(defaults.string(forKey: "whisperMode"), oldSwitch: defaults.bool(forKey: "whisper"))
        listensForWords = defaults.bool(forKey: "listensForWords")
        keepRecordingsSince = defaults.object(forKey: "keepRecordingsSince") as? Date
        tone = Shared.store?.tone() ?? .polished
        addedOnKeyboard = defaults.dictionary(forKey: "addedOnKeyboard") as? [String: Date] ?? [:]
        recent = RecentList(items: defaults.stringArray(forKey: "recent") ?? [])
        if let last = recent.items.first { store?.saveLast(last) }
        readStats()
        // Once it's turned itself off, each recording still goes after its 7 days.
        if !keepRecordings, let folder = recordingsFolder { Task.detached { KeptRecordings.prune(folder) } }
        checkUnsent()

        IslandButtons.turnOff = { [weak self] in
            // It may have started listening as the button was pressed.
            guard let self, self.flow.phase == .idle else { return }
            self.endSession("turned off in the Dynamic Island")
        }
        IslandButtons.finish = { [weak self] in
            guard let self, self.flow.handle(.stop) == .stopAndTranscribe else { return }
            self.trace("finished in the Dynamic Island")
            self.stopAndWrite()
        }

        trace("app opened, \(freeSpace) free")
        takeAddedWords()
        tellKeyboard()
        publish()
        Bell.listen(for: Bell.toApp)
        let center = NotificationCenter.default
        center.addObserver(forName: Bell.toApp, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.answerKeyboard() }
        }
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
            MainActor.assumeIsolated { if began { self?.micTaken("microphone taken by another app") } }
        }
        center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.micTaken("iOS reset its sound system") }
        }
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.micChanged() }
        }
        // Hebrew's model beside Parakeet's is the first to go (SPEC.md 4.14), and comes back once it's needed.
        // Its download carries on.
        center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.trace("memory warning, \(self.freeMemory) left")
                guard self.languages.hebrewToo else { return }
                Task {
                    guard await self.hebrew.letGoIfLoaded() else { return }
                    self.hebrewBeside.letGo()
                    self.trace("let go of Hebrew's model")
                }
            }
        }
        // Apple Intelligence may have been turned on or off in Settings meanwhile.
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.takeWritten()
                self?.readStats()
                self?.takeAddedWords()
                self?.readTone()
                guard let self, self.checkAI() else { return }
                self.publish()
            }
        }
        clearOldCopies()
        loadModel()
    }

    /// Words the keyboard learnt, or asked about and got a yes (SPEC.md 4.2), and ones taken back out.
    private func takeAddedWords() {
        let removed = store?.takeRemovedWords() ?? []
        if !removed.isEmpty {
            words.remove(removed)
            trace("\(removed.count) taken out of the dictionary from the keyboard")
        }
        let added = store?.takeAddedWords() ?? []
        guard !added.isEmpty else { return }
        for word in added { addedOnKeyboard[word.written] = .now }
        addedOnKeyboard = addedOnKeyboard.filter { Calendar.current.isDateInToday($0.value) }
        defaults.set(addedOnKeyboard, forKey: "addedOnKeyboard")
        words.add(added)
        trace("\(added.count) added to the dictionary from the keyboard")
    }

    func wasAddedToday(_ word: String) -> Bool { addedOnKeyboard[word].map(Calendar.current.isDateInToday) ?? false }

    /// The keyboard may have changed it, even in one of Vesper's own text boxes.
    func readTone() {
        if let saved = store?.tone(), saved != tone { tone = saved }
    }

    /// Not while whispering: someone whispering wants quiet. On Automatic the start sound plays
    /// until a whisper's been heard, and is left out of the judging (SPEC.md 3.4).
    private var makesSounds: Bool { sounds && !isWhispering }

    /// Whether recordings are made louder (SPEC.md 3.4): Whisper on for this session.
    private var isWhispering: Bool { whisper.isOn(whisperMode, practising: practisingWhisper) }

    /// What the keyboard needs for autocorrect (SPEC.md 9.2). It reads this when it opens.
    private func tellKeyboard() {
        let words = WordList.parse(defaults.string(forKey: "words") ?? "").map(\.written).filter { !$0.isEmpty }
        store?.save(KeyboardSettings(british: british, autocorrect: autocorrect, words: words, keyTaps: keyTaps))
        #if KEYBOARD_MIC
        store?.save(KeyboardEarSettings(
            on: earOn, model: earModel?.rawValue, readyIn: defaults.string(forKey: "modelReadyIn"), words: WordList.parse(defaults.string(forKey: "words") ?? ""),
            snippets: Snippets.decode(defaults.data(forKey: "snippets")), british: british, aiTidy: aiTidy,
            fixCorrections: fixCorrections, whisper: whisperMode == .always, whisperMode: whisperMode, languages: languages.saved))
        #endif
    }

    #if KEYBOARD_MIC
    // MARK: Listening in the keyboard (SPEC.md 9.8, a test)

    var earOn = UserDefaults.standard.object(forKey: "ear") as? Bool ?? true {
        didSet { defaults.set(earOn, forKey: "ear"); tellKeyboard() }
    }
    /// The speech model whose files the keyboard can read.
    @ObservationIgnored private lazy var earModel: SpeechModel? = {
        guard let folder = earFolder, let name = store?.earSettings()?.model, let model = SpeechModel(rawValue: name) else { return nil }
        return model.isCopied(to: folder) ? model : nil
    }()
    private var earFolder: URL? { store?.folder.appending(path: "Models", directoryHint: .isDirectory) }

    /// A copy of the speech model for the keyboard, which can't read the app's own files.
    private func shareModel() {
        guard let folder = earFolder else { return }
        let model = model
        Task {
            let began = ContinuousClock.now
            do {
                try await Task.detached { try model.copyDownload(to: folder) }.value
                guard model == self.model else { return }
                earModel = model
                tellKeyboard()
                trace("model shared with the keyboard in \(seconds(.now - began))")
            } catch {
                // The old copy may be gone too.
                if earModel?.isCopied(to: folder) == false { earModel = nil }
                tellKeyboard()
                trace("model not shared with the keyboard: \(error.localizedDescription)")
            }
        }
    }
    #endif

    /// What the keyboard wrote by itself goes in Recent: a spoken edit's yes (SPEC.md 4.13), and in
    /// the test build what it heard itself (9.8).
    private func takeWritten() {
        let written = store?.takeWritten() ?? []
        guard let last = written.last else { return }
        store?.saveLast(last)
        for text in written { recent.add(text) }
        defaults.set(recent.items, forKey: "recent")
    }

    // MARK: The model

    /// The copies of the model prepared for the last version of Vesper, over 1 GB each, which nothing
    /// else would delete (SPEC.md 9.1). Before any model loads, so none is in use.
    /// Again once the quick copy is left out, for what its tries left behind.
    private func clearOldCopies() {
        let now = PreparedCopies.madeFor(
            build: build, system: ProcessInfo.processInfo.operatingSystemVersionString, home: NSHomeDirectory(),
            quickCopy: quickCopyNote.isWorthTrying)
        let size = PreparedCopies.size(in: .cachesDirectory)
        guard PreparedCopies.areOld(madeFor: defaults.string(forKey: "copiesMadeFor"), now: now, size: size) else { return }
        let began = ContinuousClock.now
        let cleared = PreparedCopies.clear(in: .cachesDirectory)
        // Once a version, even if one wouldn't go: trying again would delete the good copies made next.
        defaults.set(now, forKey: "copiesMadeFor")
        guard size > 0 else { return }
        let space = size.formatted(.byteCount(style: .file))
        trace(cleared ? "cleared \(space) of old prepared copies in \(seconds(.now - began))" : "couldn't clear \(space) of old prepared copies")
    }

    private var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "" }

    /// How the quick copy on the main processor has done in this version of Vesper and iOS (SPEC.md 9.1).
    private var quickCopyNote: QuickCopy.Note {
        get {
            .read(defaults.data(forKey: "quickCopy"), version: build + "|" + ProcessInfo.processInfo.operatingSystemVersionString)
        }
        set { defaults.set(newValue.saved, forKey: "quickCopy") }
    }

    func loadModel() { loadModel(attempt: 0) }

    /// A download that stops is tried again a few times, carrying on from where it stopped
    /// (SPEC.md 9.1); meanwhile the card says so.
    private func loadModel(attempt: Int) {
        usingOldModel = false
        let model = model
        loadNumber += 1
        let number = loadNumber
        preparing = 0
        if attempt == 0 {
            preparingSince = .now
            readyStage = .gettingReady
            waitCard = nil
            waitDownloads = false
            downloadSpeed = DownloadSpeed()
            tuningSince = nil
            waitRetried = false
            downloadedAtStart = !languages.hebrewOnly && loadsUnderWay == 0 && !preparingHebrew && model.isDownloaded
        } else {
            waitRetried = true
        }
        modelProblem = nil
        downloadRetrying = false
        neuralEngineReady = false
        if languages.hebrewOnly { return loadHebrew(attempt: attempt, number: number) }
        // Hebrew's model stays beside Parakeet's with Hebrew ticked among others.
        if !languages.hebrewToo { Task { await hebrew.unload() } }
        watchDownload(model, number)
        publish()
        // On the main processor first (Transcriber's standInFirst), and Ready as soon as that's loaded.
        // Left out where it has failed, so it doesn't hold up the Neural Engine's copy.
        let quickCopy = quickCopyNote.isWorthTrying
        if !quickCopy, attempt == 0 { trace("no quick copy: it failed \(QuickCopy.mostFailures) times in this version") }
        loadsUnderWay += 1
        Task {
            await transcriber.useStandIn(quickCopy)
            if quickCopy { Task { await useStandIn(model, number) } }
            let started = Date.now
            // Only the last try may delete and fetch again files that won't load (SPEC.md 9.1).
            let lastTry = AppGettingReady.isLastTry(attempt)
            defer { loadsUnderWay -= 1 }
            let downloaded = await Task.detached { model.isDownloaded }.value
            do {
                do {
                    if lastTry, downloaded { trace("checking the model's files") }
                    try await transcriber.prepare(model, lastTry: lastTry)
                } catch where model == .ultra && languages.only?.isEnglish == true && (lastTry || !downloaded)
                    && SpeechModel.tidy.isDownloaded && number == loadNumber {
                    // Ultra that's there but won't load is tried again first, from its files.
                    // Not in another language: the model from before hears only English (SPEC.md 4.14).
                    try await transcriber.prepare(.tidy)
                    guard number == loadNumber else { return }
                    usingOldModel = true
                    trace("no Ultra yet, using the model from before")
                }
                guard number == loadNumber else { return }
                if preparing != nil || modelProblem != nil {
                    modelReady()
                }
                let took = await transcriber.loadTook.map { " in \(seconds($0))" } ?? ""
                trace("model ready on the Neural Engine\(took), \(freeMemory) of memory left")
                tracePrepared(since: started)
                onNeuralEngine()
            } catch {
                guard number == loadNumber else { return }
                // Already writing on the main processor: the Neural Engine is tried again next time.
                guard preparing != nil else {
                    trace("Neural Engine not ready: \(error.localizedDescription)")
                    return
                }
                let downloaded = await Task.detached { model.isDownloaded }.value
                guard number == loadNumber else { return }
                if attempt < AppGettingReady.retryWaits.count {
                    trace(downloaded ? "model didn't get ready, trying again" : "model download stopped, trying again")
                    downloadRetrying = true
                    // Not "Ready" while there's nothing loading.
                    waitRetried = true
                    publish()
                    try? await Task.sleep(for: AppGettingReady.retryWaits[attempt])
                    guard number == loadNumber else { return }
                    loadModel(attempt: attempt + 1)
                    return
                }
                preparing = nil
                modelProblem = AppGettingReady.problem(downloaded: downloaded)
                waitCard = nil
                trace("model failed")
            }
            publish()
        }
    }

    /// Whether iOS had to prepare the model for the chip again, or had kept it from last time: over a
    /// second or two, a load is slow either way (SPEC.md 9.6).
    private func tracePrepared(since started: Date) {
        Task {
            let (all, new) = await Task.detached {
                (PreparedCopies.size(in: .cachesDirectory), PreparedCopies.made(since: started, in: .cachesDirectory))
            }.value
            trace("prepared copies: \(all.formatted(.byteCount(style: .file))), \(new.formatted(.byteCount(style: .file))) of it made just now, \(freeSpace) free")
        }
    }

    /// Hebrew's own model (SPEC.md 4.14), in place of Parakeet's: downloaded with a percentage and tried
    /// again as Ultra's is, then loaded. Only one model at a time, as each takes up to 1 GB, which a
    /// background app mustn't. No stand-in on the main processor, and never shared with the keyboard.
    private func loadHebrew(attempt: Int, number: Int) {
        watchHebrewDownload(number)
        publish()
        Task {
            await transcriber.unload()
            do {
                try await hebrew.prepare()
                guard number == loadNumber else { return }
                modelReady()
                neuralEngineReady = true
                trace("Hebrew model ready")
                // Lets go of the small model that listens for dictionary words: English only.
                listenForWords()
            } catch {
                guard number == loadNumber else { return }
                let downloaded = hebrew.isDownloaded
                if attempt < AppGettingReady.retryWaits.count {
                    trace(downloaded ? "Hebrew model didn't get ready, trying again" : "Hebrew download stopped, trying again")
                    downloadRetrying = true
                    try? await Task.sleep(for: AppGettingReady.retryWaits[attempt])
                    guard number == loadNumber else { return }
                    loadModel(attempt: attempt + 1)
                    return
                }
                preparing = nil
                modelProblem = AppGettingReady.problem(downloaded: downloaded)
                waitCard = nil
                trace("Hebrew model failed: \(error.localizedDescription)")
            }
            publish()
        }
    }

    private func watchHebrewDownload(_ number: Int) {
        Task {
            while number == loadNumber, preparing != nil {
                let done = hebrew.isDownloaded ? nil : hebrew.downloaded
                readyStage = AppGettingReady.stage(downloaded: done, of: HebrewModel.size, retrying: downloadRetrying)
                updateWait(downloaded: done, total: HebrewModel.size)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// How far the download has got, from the files on the phone, each second while getting ready.
    private func watchDownload(_ model: SpeechModel, _ number: Int) {
        Task {
            while number == loadNumber, preparing != nil {
                let done = await Task.detached { model.downloaded }.value
                guard number == loadNumber else { return }
                readyStage = AppGettingReady.stage(downloaded: done, of: model.downloadSize, retrying: downloadRetrying)
                updateWait(downloaded: done, total: model.downloadSize)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// The card's bar, steps and time left, from the bytes on the phone (nil once every file is
    /// there) and how long tuning in took last time. No card for the first second: a normal open
    /// takes half a second.
    private func updateWait(downloaded: Int64?, total: Int64) {
        let now = Date.now
        // Once tuning in, it stays tuning in, even if the last try fetches a file again.
        let downloaded = tuningSince == nil ? downloaded : nil
        if let downloaded {
            waitDownloads = true
            downloadSpeed.add(downloaded, at: now.timeIntervalSinceReferenceDate)
        } else if tuningSince == nil {
            tuningSince = now
        }
        // Nothing to wait for if you can talk meanwhile.
        guard !canTalk, let since = preparingSince, now.timeIntervalSince(since) >= ReadyWait.cardAfter else { return }
        let card = ReadyWait.card(
            downloads: waitDownloads, downloaded: downloaded, total: total, bytesPerSecond: downloadSpeed.bytesPerSecond,
            tuningIn: tuningSince.map { now.timeIntervalSince($0) } ?? 0,
            expected: ReadyWait.expected(last: defaults.object(forKey: tuningKey) as? Double))
        waitCard = ReadyWait.onward(card, after: waitCard)
    }

    /// How long tuning in took last time, kept apart for Hebrew's own model, which has no stand-in.
    private var tuningKey: String { languages.hebrewOnly ? "tuningSecondsHebrew" : "tuningSeconds" }

    /// Once it's ready: remembers how long tuning in took, for next time's time left, and after a
    /// wait of some seconds says Ready for a moment, with a sound and a tap, so nobody has to watch.
    private func finishWait() {
        let now = Date.now
        if let tuningSince, !waitRetried, now.timeIntervalSince(tuningSince) >= ReadyWait.cardAfter {
            defaults.set(now.timeIntervalSince(tuningSince), forKey: tuningKey)
        }
        tuningSince = nil
        // No sound if nobody had to wait: it could play into what they're saying.
        guard !canTalk, let card = waitCard, let since = preparingSince, now.timeIntervalSince(since) >= ReadyWait.soundAfter else {
            waitCard = nil
            return
        }
        waitCard = ReadyWait.readyCard(downloads: card.steps.count == 3)
        if makesSounds { Sounds.play(.ready) }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let shown = waitCard
        Task {
            try? await Task.sleep(for: ReadyWait.readyFor)
            if waitCard == shown { waitCard = nil }
        }
    }

    /// The speech model on the main processor, once it's downloaded, while the Neural Engine's copy
    /// gets ready: minutes after an install, so Vesper can be used straight away (17 Dec 2026).
    private func useStandIn(_ model: SpeechModel, _ number: Int) async {
        while number == loadNumber, preparing != nil, !(await Task.detached { model.isDownloaded }.value) {
            try? await Task.sleep(for: .seconds(2))
        }
        guard number == loadNumber, preparing != nil else { return }
        let began = ContinuousClock.now
        trace("getting the quick copy ready, \(freeMemory) of memory left")
        quickCopyNote.started()
        let outcome = await transcriber.prepareStandIn(model)
        quickCopyNote.ended(outcome)
        if case .failed(let why) = outcome { trace("quick copy failed after \(seconds(.now - began)), \(why)") }
        guard outcome == .ready, number == loadNumber, preparing != nil else { return }
        trace("ready on the main processor in \(seconds(.now - began)), while the Neural Engine gets ready")
        modelReady()
        publish()
    }

    /// After a reading worked: the model's ready, and on the Neural Engine too unless the main
    /// processor read it (a load that failed may have worked since).
    private func readWorked() async {
        if preparing != nil || modelProblem != nil { modelReady() }
        if !neuralEngineReady, await transcriber.isReady(model) { onNeuralEngine() }
    }

    private func modelReady() {
        if let since = preparingSince { trace("model took \(Int(Date.now.timeIntervalSince(since))) seconds") }
        if preparing != nil { finishWait() } else { waitCard = nil }
        preparing = nil
        preparingSince = nil
        modelProblem = nil
        // Pieces of a download that stopped, once the model is all there.
        let model = model
        Task.detached { model.removeLeftovers() }
        // 600 MB that can be downloaded again: keep it out of iCloud backups.
        var folder = URL.applicationSupportDirectory.appending(path: "FluidAudio", directoryHint: .isDirectory)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
    }

    /// Once the Neural Engine's copy is ready, not the main processor's (the test keyboard loads
    /// its own only then: both getting ready at once is too much for an iPhone).
    /// Also when the words are listened for and the old model goes, as both would hold up, or
    /// be needed by, the Neural Engine while it gets ready.
    private func onNeuralEngine() {
        guard !neuralEngineReady else { return }
        neuralEngineReady = true
        listenForWords()
        prepareHebrewToo()
        // Ultra replaced Bark 3.0 Clean on the iPhone: its 400 MB would only sit there.
        // Not while it's the one in use, with Ultra's files there but not loading.
        if model == .ultra, !usingOldModel, SpeechModel.ultra.isDownloaded { SpeechModel.tidy.removeDownload() }
        #if KEYBOARD_MIC
        defaults.set(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String, forKey: "modelReadyIn")
        shareModel()
        #endif
    }

    /// The dictionary as it was when the speech model was last told which words to listen for.
    @ObservationIgnored private var listenedFor: [WordEntry]?

    /// Not until the speech model is ready on the Neural Engine: the small one that listens for
    /// words would hold it up.
    private func listenForWords() {
        guard preparing == nil, modelProblem == nil, neuralEngineReady else { return }
        // Only in English alone (SPEC.md 4.14), as on the Mac.
        let dictionary = listensForWords && languages.only?.isEnglish == true ? words.rows.compactMap(\.entry) : []
        guard dictionary != listenedFor else { return }
        listenedFor = dictionary
        let checker = UITextChecker()
        let wanted = ListenFor.words(in: dictionary) { word in
            let all = NSRange(location: 0, length: word.utf16.count)
            return checker.rangeOfMisspelledWord(in: word, range: all, startingAt: 0, wrap: false, language: "en_GB").location == NSNotFound
        }
        Task {
            let began = ContinuousClock.now
            if await transcriber.listen(for: wanted) {
                trace("listening for \(wanted.count) words, ready in \(seconds(.now - began))")
            } else {
                // Tried again at the next dictation.
                if listenedFor == dictionary { listenedFor = nil }
                trace("can't listen for words yet")
            }
        }
    }

    // MARK: Sessions

    /// Turns the microphone on. Only works while the app is on screen, which is
    /// why the keyboard has to open the app to start a session.
    func startSession() async -> Bool {
        if sessionOn && mic.isRunning { return true }
        guard await AVAudioApplication.requestRecordPermission() else {
            micProblem = "Your mic is off for Vesper. Turn it on in Settings."
            trace("microphone not allowed")
            return false
        }
        do {
            try turnMicOn()
        } catch {
            micProblem = "The mic didn't start. Try again in a moment."
            trace("microphone failed to start")
            return false
        }
        micProblem = nil
        if !sessionOn {
            session.start(at: .now)
            forgetWhisper()
            startHeartbeat()
            trace("session started")
        } else {
            trace("microphone restarted")
        }
        publish()
        return true
    }

    private func turnMicOn() throws {
        let audio = AVAudioSession.sharedInstance()
        // Music keeps playing, through the speaker or AirPods as before; the iPhone's own microphone listens.
        try audio.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
        // Without this, iOS keeps the whole phone's taps and sounds quiet while the microphone is on.
        try? audio.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try audio.setActive(true)
        try mic.start()
    }

    func endSession(_ why: String) {
        guard sessionOn else { return }
        if flow.cancel() == .cancelRecording {
            stopAhead()
            _ = mic.endCapture()
            longestRecording?.invalidate()
        }
        mic.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        session.end()
        forgetWhisper()
        endAfterDictation = false
        openedFromKeyboard = false
        heartbeat?.invalidate()
        heartbeat = nil
        trace("session ended: \(why)")
        publish()
    }

    /// The keyboard opened murmur://start.
    func openedByKeyboard(fromElsewhere: Bool) {
        trace("opened by keyboard")
        if fromElsewhere { timesOpenedByKeyboard += 1 }
        Task {
            if await startSession() {
                endAfterDictation = false
                // In Vesper's own practice box there's nowhere to go back to.
                openedFromKeyboard = fromElsewhere
            }
        }
    }

    /// Asked every 10 seconds while Apple Intelligence downloads, so the app catches up once it's ready (SPEC.md 9.1).
    func recheckAI() {
        if checkAI() { publish() }
    }

    /// Whether Apple Intelligence has changed: turned on or off, downloaded, or removed to make space.
    @discardableResult private func checkAI() -> Bool {
        let now = OnDeviceAI.state
        guard now != aiState else { return false }
        aiState = now
        trace("Apple Intelligence: \(now.rawValue)")
        return true
    }

    private func startHeartbeat() {
        heartbeat?.invalidate()
        heartbeat = Timer.scheduledTimer(withTimeInterval: KeyboardLink.heartbeatEvery, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.beat() }
        }
    }

    private func beat() {
        // Apple Intelligence may finish downloading, or be turned off, while the app is in the background.
        checkAI()
        if session.shouldEnd(at: .now, phase: flow.phase) {
            endSession("unused for \(micReady.rawValue)")
        } else if flow.phase == .idle && !mic.isRunning {
            // The microphone stopped without telling us: start it again, or end
            // the session so the keyboard knows to open the app.
            do { try turnMicOn(); trace("microphone restarted") } catch { endSession("microphone stopped") }
        } else {
            publish(ring: false)
        }
    }

    /// A phone call or Siri took the microphone, or iOS reset its sound system.
    private func micTaken(_ why: String) {
        guard sessionOn else { return }
        if flow.handle(.stop) == .stopAndTranscribe { stopAndWrite() }
        endSession(why)
    }

    /// AirPods in or out: iOS stops the microphone and it has to be started again.
    private func micChanged() {
        guard sessionOn, !mic.isRunning else { return }
        if flow.handle(.stop) == .stopAndTranscribe { stopAndWrite() }
        do {
            try mic.start()
            trace("microphone restarted after a change")
        } catch {
            endSession("microphone changed and couldn't restart")
        }
    }

    // MARK: Dictation

    /// The app's own Talk button. If no keyboard session is on, the microphone
    /// goes off again once the text is written.
    func talk() {
        readTone()
        switch flow.phase {
        case .idle:
            Task {
                let wasOn = sessionOn
                guard await startSession() else { return }
                if !wasOn { endAfterDictation = true }
                if flow.handle(.start) == .startRecording { startRecording(id: 0, tone: tone, command: false, selection: nil) }
            }
        case .recording:
            if flow.handle(.stop) == .stopAndTranscribe { stopAndWrite() }
        case .transcribing:
            break
        }
    }

    private func saveMode() {
        defaults.set(mode.aiTidy, forKey: "aiTidy")
        defaults.set(mode.typeAsISpeak, forKey: "typeAsISpeak")
        tellKeyboard()
    }

    private func answerKeyboard() {
        let request = store?.request()
        guard KeyboardLink.isNew(request, lastAnswered: lastRequest), let request else { return }
        lastRequest = request.id
        trace("keyboard asked to \(request.kind.rawValue)")
        store?.forgetBefore(of: request.id)
        takeAddedWords()
        readTone()
        guard sessionOn else { return }
        if request.kind == .turnOff {
            endSession("turned off from the keyboard")
            return
        }
        if request.kind == .whisperOn || request.kind == .whisperOff {
            chooseWhisper(request.kind == .whisperOn)
            return
        }
        // A keyboard dictation keeps the session going, even if the app's Talk button started it.
        endAfterDictation = false
        switch flow.handle(request.kind) {
        case .startRecording:
            startRecording(id: request.id, tone: request.tone ?? store?.tone() ?? .polished,
                           command: request.kind == .command, selection: request.selection, before: request.before)
        case .stopAndTranscribe: stopAndWrite()
        case .cancelRecording:
            stopLive()
            stopAhead()
            _ = mic.endCapture()
            longestRecording?.invalidate()
            command = false
            selection = nil
            trace("recording thrown away")
            publish()
        case .nothing: publish()
        }
    }

    private func startRecording(id: Int, tone: Tone, command: Bool, selection: String?, before: String? = nil) {
        mic.beginCapture()
        listenForWords()
        recording = id
        recordingSince = .now
        // Automatic listens out for a whisper until one's heard in this session (SPEC.md 3.4).
        whisperEar = whisper.listens(whisperMode) && !practisingWhisper ? WhisperEar(sampleRate: mic.sampleRate) : nil
        startSound = makesSounds ? Int(Loudness.startSound * mic.sampleRate) : 0
        whisperHeard = startSound
        listenForWhispers(id: id)
        recordingTone = tone
        self.command = command
        self.selection = command ? selection : nil
        self.before = command ? nil : before
        stopLive()
        // Not unless it's asked about one of the languages ticked (SPEC.md 4.14).
        if let asked = languages.list.first(where: \.isTidiedByAI), aiTidy || (spokenEdits && !typeAsISpeak && languages.hasEnglish), !command {
            OnDeviceAI.warmUpTidy(british: british, language: asked)
        }
        // Only for the keyboard: the app's own Talk button has nowhere to type.
        // Not in Hebrew alone, whose model writes once you stop (SPEC.md 4.14).
        let live = typeAsISpeak && languages.typesAsYouSpeak && !command && id != 0
        if live { startLive(id: id) }
        stopAhead()
        heardWords = nil
        if !live, !command { startAhead() }
        result = nil
        note = nil
        session.used(at: .now)
        longestRecording?.invalidate()
        longestRecording = Timer.scheduledTimer(withTimeInterval: PhoneSession.longestRecording, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.flow.handle(.stop) == .stopAndTranscribe else { return }
                self.trace("15 minute limit")
                self.stopAndWrite()
            }
        }
        // The keyboard plays its own.
        if id == 0, makesSounds { Sounds.play(.start) }
        trace(command ? "listening for a command\(self.selection.map { " about \($0.count) selected characters" } ?? "")" : "listening")
        publish()
    }

    // MARK: Whisper mode's Automatic (SPEC.md 3.4)

    private func listenForWhispers(id: Int) {
        whisperLoop?.cancel()
        whisperLoop = nil
        guard whisperEar != nil else { return }
        whisperLoop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.5))
                guard let self, !Task.isCancelled, self.flow.phase == .recording, self.recording == id else { return }
                self.hearWhispers()
            }
        }
    }

    /// The part of the recording the whisper check hasn't heard yet; `all` is the whole recording once stopped.
    /// A whisper heard turns Whisper on for the rest of the session, and the keyboard says so.
    private func hearWhispers(in all: [Float]? = nil) {
        guard var ear = whisperEar, whisper.listens(whisperMode) else { return }
        let new = all.map { whisperHeard < $0.count ? Array($0[whisperHeard...]) : [] } ?? mic.heard(from: whisperHeard)
        whisperHeard += new.count
        ear.hear(new)
        whisperEar = ear
        guard ear.isWhispering, whisper.heardAWhisper(whisperMode) else { return }
        stopListeningForWhispers()
        whisperHeardAt = .now
        trace("heard a whisper: on until the mic goes off")
        whisperChanged()
    }

    /// The keyboard's Whisper button tapped on or off: so until the mic goes off.
    private func chooseWhisper(_ on: Bool) {
        let was = isWhispering
        whisper.choose(on)
        stopListeningForWhispers()
        trace("whisper \(on ? "on" : "off"), tapped on the keyboard")
        if isWhispering != was { whisperChanged() } else { publish() }
    }

    private func stopListeningForWhispers() {
        whisperEar = nil
        whisperLoop?.cancel()
        whisperLoop = nil
    }

    /// A new session, none, or a new choice in Settings: Whisper starts again as Settings says.
    private func forgetWhisper() {
        whisper = WhisperSession()
        whisperHeardAt = nil
    }

    /// What's been read so far was read at the old loudness, so the faster finish starts again.
    private func whisperChanged() {
        if flow.phase == .recording, ahead != nil {
            stopAhead()
            startAhead()
        }
        publish()
    }

    // MARK: Type as I speak (SPEC.md 9.4)

    /// Reads the whole recording again about once a second, as the Mac does, and tells the
    /// keyboard the words so far.
    private func startLive(id: Int) {
        live = LiveTranscript()
        liveText = nil
        liveLoop = Task { [weak self] in
            var samples: [Float] = []
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled, self.flow.phase == .recording, self.recording == id else { return }
                samples += self.mic.heard(from: samples.count)
                let rate = self.mic.sampleRate
                guard rate > 0, samples.count > Int(rate) else { continue }
                guard let words = await self.readLive(samples, sampleRate: rate), !Task.isCancelled, self.recording == id else { continue }
                // With Hebrew among others, not the sentences Hebrew's model writes once you stop (SPEC.md 4.14).
                let shown = self.languages.hebrewToo ? LanguageMix.sure(words) : words
                if self.live.heard(shown, now: Double(samples.count) / rate) {
                    self.liveText = LiveText(id: id, text: self.shapeLive().text)
                    self.publish()
                }
            }
        }
    }

    /// The words in a recording so far, with the Whisper boost if it's on (SPEC.md 3.4). Loudness
    /// isn't used on the phone, so the boost needn't be taken off again.
    private func readLive(_ samples: [Float], sampleRate: Double) async -> [HeardWord]? {
        return try? await transcriber.words(await louder(samples), sampleRate: sampleRate, model: model)
    }

    // MARK: A faster finish (SPEC.md 4.11)

    /// The AI's part of this dictation, with its settings as they are now. It reads along only if
    /// the AI has something to do.
    private func startAhead() {
        let (rate, model, languages) = (mic.sampleRate, model, languages)
        let reader = newAhead()
        ahead = (reader, model)
        // Apple's model is asked ahead only in one language it knows (SPEC.md 4.14); with more, each
        // part is asked about at the end.
        let asks = aiAvailable && Self.askedAhead(languages) != nil && (aiTidy || fixCorrections)
        // The app's own Talk button doesn't show the words, nor does Hebrew alone, whose model writes
        // once you stop (SPEC.md 4.14): reading along with it would only make the end wait.
        let id = recording
        guard asks || (id != 0 && languages.typesAsYouSpeak) else { return }
        let show: @MainActor (String) -> Void = { [weak self] raw in
            guard let self, self.flow.phase == .recording, self.recording == id else { return }
            self.heardWords = Listening.lastWords(of: self.written(raw).text)
            self.publish()
        }
        reader.start(
            sampleRate: rate, asks: asks,
            heard: { [weak self] from in self?.mic.heard(from: from) ?? [] },
            // Not unless the model is there: the dictation would wait for it twice. Nor with one that's
            // since been changed, which would load it again in place of the new one.
            read: { [weak self] samples in
                guard let self, self.preparing == nil, self.modelProblem == nil, self.model == model, self.languages == languages else { return nil }
                return try? await self.read(samples, sampleRate: rate, model: model, languages: languages, final: false)
            },
            show: id == 0 ? nil : show)
    }

    /// The one language Apple's model is asked about while you talk: the only one ticked, if it knows it.
    private static func askedAhead(_ languages: SpokenLanguages) -> DictationLanguage? {
        languages.only.flatMap { $0.isTidiedByAI ? $0 : nil }
    }

    /// `alone`: with no text before the cursor, for Try again, which isn't typed into anything.
    private func newAhead(alone: Bool = false) -> ReadAhead {
        let words = self.words.rows.compactMap(\.entry)
        let snippets = self.words.snippets
        let (british, languages, last, before, model) = (british, languages, lastLanguage, alone ? nil : before, model)
        let ahead = Self.askedAhead(languages)
        let (fixOn, tidyOn) = (fixCorrections, aiTidy)
        let (fix, tidy) = (fixOn && ahead != nil, tidyOn && ahead != nil)
        let triggers = snippets.map(\.trigger)
        let protected = tidyOn ? AITidy.protected(snippets: snippets, words: words, british: british) : []
        return ReadAhead(
            fix: fix, tidy: tidy, british: british, before: before, triggers: triggers, protected: protected,
            language: ahead ?? .english,
            write: { [weak self] raw, fix, tidy in
                // The tone can be changed while you talk.
                let style = await self?.recordingTone.style ?? .normal
                // In one language Apple's model knows, the pieces it was asked about as you talked;
                // otherwise each part in its own language, now (SPEC.md 4.14).
                return await Tidy.dictation(
                    model.withoutFillers(raw, among: languages), words: words, snippets: snippets, british: british,
                    languages: languages, last: last, style: style, before: before,
                    edit: { _ in nil },
                    fix: { text, language in
                        if ahead != nil { return await fix(text) }
                        return fixOn ? try? await OnDeviceAI.fixSelfCorrection(in: text, keeping: triggers, language: language) : nil
                    },
                    tidy: { text, language, first in
                        if ahead != nil { return await tidy(text) }
                        return tidyOn ? try? await OnDeviceAI.tidy(
                            text, keeping: protected, british: british, before: first ? before : nil, language: language) : nil
                    })
            })
    }

    private func stopAhead() {
        ahead?.reader.stop()
        ahead = nil
    }

    /// A recording as text, with the Whisper boost if it's on (SPEC.md 3.4). Off the main thread:
    /// a long recording is millions of samples.
    /// With Hebrew among others (SPEC.md 4.14), the sentences Ultra couldn't make out are heard again
    /// by Hebrew's model once you stop (`final`); while you talk, they're left out.
    private func read(
        _ samples: [Float], sampleRate: Double, model: SpeechModel, languages: SpokenLanguages, final: Bool = true
    ) async throws -> String {
        // Hebrew alone has its own model (SPEC.md 4.14).
        if languages.hebrewOnly { return try await hebrew.transcribe(await louder(samples), sampleRate: sampleRate) }
        let audio = await louder(samples)
        guard languages.hebrewToo else { return try await transcriber.transcribe(audio, sampleRate: sampleRate, model: model) }
        let heard = try await transcriber.heard(audio, sampleRate: sampleRate, model: model)
        guard final else { return LanguageMix.sure(heard.words).map(\.text).joined(separator: " ") }
        return await heardAgain(heard.words, in: audio, sampleRate: sampleRate) ?? heard.text
    }

    /// The text of `words` with what Hebrew's model heard where Ultra couldn't make it out, or nil
    /// if it changed nothing. Not until the model is ready: a dictation never waits for it.
    private func heardAgain(_ words: [HeardWord], in samples: [Float], sampleRate: Double) async -> String? {
        let began = ContinuousClock.now
        let rewritten = await hebrew.rewrite(words, in: samples, sampleRate: sampleRate)
        guard rewritten.count > 0 else {
            // Let go of after a memory warning, or not downloaded yet.
            prepareHebrewToo(wanted: rewritten.missed)
            return nil
        }
        trace("heard \(rewritten.count) part\(rewritten.count == 1 ? "" : "s") again in Hebrew in \(seconds(.now - began))")
        return rewritten.text
    }

    /// After a reading failed while the model was getting ready: waits for the app's own tries at loading
    /// it (SPEC.md 9.1), as the recording is said to wait for the model. False if there's nothing to
    /// wait for, or it never got ready.
    private func modelCame(_ model: SpeechModel) async -> Bool {
        guard preparing != nil else { return false }
        trace("the dictation waits for the model")
        while preparing != nil { try? await Task.sleep(for: .milliseconds(250)) }
        return modelProblem == nil && self.model == model
    }

    /// The recording made louder if Whisper's on (SPEC.md 3.4), judged after the start sound if it
    /// played. It doesn't when Whisper's on from the start (as on Always), so then it's all judged.
    private func louder(_ samples: [Float]) async -> [Float] {
        guard isWhispering else { return samples }
        let after = startSound
        return await Task.detached { Loudness.boosted(samples, maxGain: Loudness.whisperGain, after: after) }.value
    }

    private func stopLive() {
        liveLoop?.cancel()
        liveLoop = nil
        liveText = nil
    }

    /// The live words as they'd be written: tidied by the fixed rules, without the AI.
    private func shapeLive() -> Dictation { written(live.text) }

    private func written(_ raw: String) -> Dictation {
        let words = self.words.rows.compactMap(\.entry)
        return Tidy.dictation(
            model.withoutFillers(raw, among: languages), words: words, snippets: self.words.snippets, british: british,
            languages: languages, last: lastLanguage, style: recordingTone.style, before: before)
    }

    /// Call after `flow` has moved to transcribing.
    private func stopAndWrite() {
        longestRecording?.invalidate()
        // It can be changed while you talk.
        readTone()
        recordingTone = tone
        let samples = mic.endCapture()
        // The last of it, so the end's sounds and reading go by the whole recording.
        whisperLoop?.cancel()
        whisperLoop = nil
        hearWhispers(in: samples)
        let sampleRate = mic.sampleRate
        let spoken = Double(samples.count) / max(1, sampleRate)
        let id = recording
        let model = model
        let words = self.words.rows.compactMap(\.entry)
        let british = british
        let languages = languages
        let modelName = languages.hebrewOnly ? "hebrew" : model.rawValue
        let command = command
        let selection = selection
        let typedLive = liveLoop != nil
        let ahead = self.ahead.flatMap { $0.model == model ? $0.reader : nil } ?? newAhead()
        stopAhead()
        let liveLoop = self.liveLoop
        self.liveLoop = nil
        liveLoop?.cancel()
        if id == 0, makesSounds { Sounds.play(.stop) }
        trace("writing \(Int(spoken)) seconds")
        publish()
        // If the session ends now (a phone call), iOS would pause the app
        // mid-write; this asks for time to finish.
        let background = UIApplication.shared.beginBackgroundTask(withName: "Writing a dictation")
        // Kept until its text is out, so one that fails, or that iOS stops part way, can be tried again.
        let folder = unsentFolder
        let saving = command ? nil : Task.detached { Unsent.save(samples, sampleRate: sampleRate, in: folder) }
        Task {
            let raw: String
            if typedLive {
                // A reading under way finishes first; then the whole recording once more (SPEC.md 9.4).
                await liveLoop?.value
                let silence = [Float](repeating: 0, count: Int(LiveTranscript.endSilence * sampleRate))
                // Once more if it fails: otherwise the last words would be lost.
                var final = await readLive(samples + silence, sampleRate: sampleRate)
                if final == nil {
                    _ = await modelCame(model)
                    final = await readLive(samples + silence, sampleRate: sampleRate)
                }
                // With Hebrew among others, what Hebrew's model hears where Ultra couldn't make it out
                // (SPEC.md 4.14), or, if it isn't ready, every word as Ultra wrote it.
                var hebrewToo: String?
                if let final {
                    live.finished(languages.hebrewToo ? LanguageMix.sure(final) : final)
                    if languages.hebrewToo {
                        hebrewToo = await heardAgain(final, in: await louder(samples + silence), sampleRate: sampleRate)
                            ?? final.map(\.text).joined(separator: " ")
                    }
                    await readWorked()
                    if keepRecordings, !command, let folder = recordingsFolder {
                        let heard = hebrewToo ?? live.text
                        Task.detached { KeptRecordings.save(samples, sampleRate: sampleRate, model: modelName, heard: heard, in: folder) }
                    }
                } else {
                    trace("couldn't read the last words")
                }
                let said = hebrewToo ?? live.text
                let dictation = hebrewToo.map(written) ?? shapeLive()
                noteLanguage(of: said)
                // Whether any words went to the keyboard to type, so it knows part may be there already.
                let shown = !(liveText?.text.isEmpty ?? true)
                liveText = nil
                let problem = final == nil ? (dictation.text.isEmpty ? "Couldn't make that out. Try again?" : "Missed the last few words. Say them again?") : nil
                finish(PhoneResult(id: id, text: dictation.text, problem: problem, pressEnter: dictation.pressEnter, typedLive: shown), said: model.withoutFillers(said, among: languages), seconds: final == nil ? 0 : spoken)
                await settleUnsent(saving, worked: final != nil)
                UIApplication.shared.endBackgroundTask(background)
                return
            }
            do {
                let began = ContinuousClock.now
                await ahead.lastReading()
                do {
                    raw = try await read(samples, sampleRate: sampleRate, model: model, languages: languages)
                } catch {
                    guard await modelCame(model) else { throw error }
                    raw = try await read(samples, sampleRate: sampleRate, model: model, languages: languages)
                }
                let mainProcessor = await transcriber.usedStandIn ? " on the main processor" : ""
                trace("read in \(seconds(ContinuousClock.now - began))\(mainProcessor)")
                if keepRecordings, !command, let folder = recordingsFolder {
                    let heard = raw
                    Task.detached { KeptRecordings.save(samples, sampleRate: sampleRate, model: modelName, heard: heard, in: folder) }
                }
                await readWorked()
            } catch {
                finish(PhoneResult(id: id, text: "", problem: "Couldn't make that out. Try again?"))
                await settleUnsent(saving, worked: false)
                UIApplication.shared.endBackgroundTask(background)
                return
            }
            if command {
                // Command Mode's instructions are English (SPEC.md 2.7).
                let instruction = Tidy.finish(model.withoutFillers(raw, in: .english), words: words, british: british)
                finish(await answer(instruction, about: selection, id: id, words: words, british: british))
            } else if let change = await spokenEdit(in: raw, model: model, words: words, british: british, languages: languages) {
                // "Delete all that, let's start again" (SPEC.md 4.13): written both ways, as the
                // answer comes from the keyboard (or Home) once the app has finished. With English
                // among others, over the whole dictation (4.14).
                let (yes, no) = await writeBothWays(raw, change: change, model: model, words: words, british: british, languages: languages)
                noteLanguage(of: raw)
                // Nothing to ask if the change made no difference in the end.
                let edit = PhoneEdit.asking(change.question, yes: yes, no: no)
                if edit != nil { trace("asking about a spoken edit") }
                finish(PhoneResult(id: id, text: no.text, pressEnter: no.pressEnter, edit: edit), said: model.withoutFillers(raw, among: languages), seconds: spoken)
                await settleUnsent(saving, worked: true)
            } else {
                // Punctuation, capitals, small slips (SPEC.md 4.11) and "no wait, I mean" (4.8), as on the Mac.
                let began = ContinuousClock.now
                let (dictation, report) = await ahead.finish(raw)
                traceAI(report, took: ContinuousClock.now - began)
                noteLanguage(of: raw)
                finish(PhoneResult(id: id, text: dictation.text, pressEnter: dictation.pressEnter), said: model.withoutFillers(raw, among: languages), seconds: spoken)
                await settleUnsent(saving, worked: true)
            }
            UIApplication.shared.endBackgroundTask(background)
        }
    }

    /// Once a dictation's text is out its recording goes; if it didn't come through, it's offered.
    private func settleUnsent(_ saving: Task<Void, Never>?, worked: Bool) async {
        guard let saving else { return }
        await saving.value
        let folder = unsentFolder
        if worked {
            // Only the newest is kept, so one from before has gone too.
            await Task.detached { Unsent.remove(from: folder) }.value
            unsentAt = nil
        } else {
            unsentAt = Unsent.savedAt(in: folder)
            trace(unsentAt == nil ? "couldn't keep a dictation that didn't come through" : "kept a dictation that didn't come through")
        }
    }

    /// One kept from before, perhaps from a dictation iOS stopped part way; an old one goes.
    private func checkUnsent() {
        let folder = unsentFolder
        guard let at = Unsent.savedAt(in: folder) else { return }
        if Unsent.offer(savedAt: at) { unsentAt = at } else { Unsent.remove(from: folder) }
    }

    /// Try again (SPEC.md 9.1): the kept recording read and written once more; the text goes in
    /// Recent and is copied, as with Talk.
    func retryUnsent() {
        guard !retrying, phase == .idle, let shown = unsentAt else { return }
        let folder = unsentFolder
        retrying = true
        // With today's settings, as a new dictation would be.
        let (model, languages) = (model, languages)
        trace("trying a kept dictation again")
        Task {
            defer { retrying = false }
            // Read off the main thread: a long one is many megabytes.
            guard let (samples, sampleRate) = await Task.detached(operation: { Unsent.load(from: folder) }).value else {
                if unsentAt == shown { unsentAt = nil }
                return
            }
            guard let raw = try? await read(samples, sampleRate: sampleRate, model: model, languages: languages),
                  !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                note = Unsent.stillNothing
                trace("couldn't write the kept dictation")
                return
            }
            let (dictation, report) = await newAhead(alone: true).finish(raw)
            traceAI(report, took: .zero)
            guard !dictation.text.isEmpty else {
                note = Unsent.stillNothing
                return
            }
            recent.add(dictation.text)
            defaults.set(recent.items, forKey: "recent")
            store?.saveLast(dictation.text)
            store?.count(model.withoutFillers(raw, among: languages), seconds: Double(samples.count) / max(1, sampleRate), at: .now)
            readStats()
            lastText = dictation.text
            note = "Copied"
            UIPasteboard.general.string = dictation.text
            forgetUnsent(shown)
            trace("wrote the kept dictation, \(dictation.text.count) characters")
        }
    }

    /// Delete on the card, or once it has worked: only the one saved at `savedAt`, so a newer
    /// dictation's recording, saved meanwhile, stays.
    func forgetUnsent(_ savedAt: Date? = nil) {
        guard let savedAt = savedAt ?? unsentAt else { return }
        if unsentAt == savedAt { unsentAt = nil }
        let folder = unsentFolder
        Task.detached { if Unsent.savedAt(in: folder) == savedAt { Unsent.remove(from: folder) } }
    }

    /// For the trace: what the AI did and how long you waited for it, never the words.
    private func traceAI(_ report: TidyAhead.Report, took: Duration) {
        if report.fixed { trace("fixed a self-correction") }
        let pieces = report.pieces == 0 ? "" : ", \(report.pieces) pieces, \(report.early) done early, \(report.changed) changed, \(report.late) not done"
        trace("AI took \(seconds(took))\(pieces)")
        if let problem = report.problem { trace("AI problem: \(problem) (\(whereApp))") }
    }

    private func seconds(_ duration: Duration) -> String { String(format: "%.2f seconds", duration / .seconds(1)) }

    /// Command Mode (SPEC.md 9.7): Apple Intelligence's answer to the spoken
    /// instruction. The keyboard adds its own spaces, so none are added here.
    private func answer(_ instruction: String, about selection: String?, id: Int, words: [WordEntry], british: Bool) async -> PhoneResult {
        guard !instruction.isEmpty else { return PhoneResult(id: id, text: "", problem: "Didn't catch that. Try again?") }
        do {
            let text = try await OnDeviceAI.command(
                instruction, selection: selection, words: words, british: british, addSpace: false)
            trace("Apple Intelligence answered (\(whereApp))")
            return PhoneResult(id: id, text: text, replacesSelection: selection != nil)
        } catch {
            trace("Apple Intelligence didn't answer: \(error) (\(whereApp))")
            return PhoneResult(id: id, text: "", problem: OnDeviceAI.message(for: error))
        }
    }

    /// For the trace: whether iOS had the app on screen, since Apple
    /// Intelligence may answer less in the background (SPEC.md 9.7).
    private var whereApp: String {
        UIApplication.shared.applicationState == .active ? "app on screen" : "app in the background"
    }

    /// `said` is what was dictated, for the statistics; nothing for Command Mode.
    private func finish(_ finished: PhoneResult, said: String = "", seconds: Double = 0) {
        flow.finished()
        command = false
        selection = nil
        session.used(at: .now)
        result = finished
        // A spoken edit's yes from the keyboard since the last one goes first (SPEC.md 4.13).
        takeWritten()
        if !finished.text.isEmpty {
            // With a spoken edit, every word as said: the change goes in after a yes.
            recent.add(finished.text)
            defaults.set(recent.items, forKey: "recent")
            store?.saveLast(finished.text)
            store?.count(said, seconds: seconds, at: .now)
            readStats()
        }
        editQuestion = nil
        if finished.id == 0 {
            if finished.problem == nil, let edit = finished.edit {
                // Talk in the app: Home asks, and copies what the answer chooses.
                editQuestion = EditQuestion(edit: edit, said: finished.text, saidPressEnter: finished.pressEnter ?? false)
                lastText = nil
                note = nil
            } else if finished.text.isEmpty && finished.pressEnter == true {
                lastText = nil
                note = nil
            } else if finished.text.isEmpty {
                lastText = nil
                note = finished.problem ?? "Didn't catch that. Try again?"
            } else {
                lastText = finished.text
                note = "Copied"
                UIPasteboard.general.string = finished.text
            }
        }
        trace(finished.problem == nil ? "wrote \(finished.text.count) characters" : "couldn't write")
        publish()
        if endAfterDictation { endSession("the app's dictation is done") }
    }

    // MARK: Spoken edits (SPEC.md 4.13)

    /// A spoken edit to ask about, or nil. As on the Mac, not in the "As said" and Code tones,
    /// which get no AI; without Apple Intelligence only the clear ones are spotted. One a
    /// dictation on the iPhone, as each question means writing it twice more.
    /// Its cues are English, so not unless English is ticked (SPEC.md 4.14). With others too, it's
    /// asked about the whole dictation, as on the Mac.
    private func spokenEdit(
        in raw: String, model: SpeechModel, words: [WordEntry], british: Bool, languages: SpokenLanguages
    ) async -> SpokenEdit.Proposal? {
        guard spokenEdits, recordingTone.style.usesAI, languages.hasEnglish else { return nil }
        let asked = languages.only?.isEnglish == true
            ? SpokenEdit.askedAbout(model.withoutFillers(raw, in: .english), words: words, british: british)
            : SpokenEdit.askedAbout(model.withoutFillers(raw, among: languages), words: words, british: british, languages: languages, last: lastLanguage)
        return try? await OnDeviceAI.spokenEdit(in: asked)
    }

    /// The dictation with the change (then the "no wait" fix and the AI tidy-up) and without it.
    private func writeBothWays(
        _ raw: String, change: SpokenEdit.Proposal, model: SpeechModel, words: [WordEntry], british: Bool, languages: SpokenLanguages
    ) async -> (yes: Dictation, no: Dictation) {
        let snippets = self.words.snippets
        let triggers = snippets.map(\.trigger)
        let (fixOn, tidyOn, before, last, style) = (fixCorrections, aiTidy, before, lastLanguage, recordingTone.style)
        let protected = AITidy.protected(snippets: snippets, words: words, british: british)
        guard languages.only?.isEnglish != true else {
            return await SpokenEdit.bothWays(
                model.withoutFillers(raw, in: .english), change: change, words: words, snippets: snippets, british: british,
                style: style, before: before,
                fix: { text in fixOn ? try? await OnDeviceAI.fixSelfCorrection(in: text, keeping: triggers) : nil },
                tidy: { text in tidyOn ? try? await OnDeviceAI.tidy(text, keeping: protected, british: british, before: before) : nil })
        }
        // As SpokenEdit.bothWays, over each part in its own language: after a no, every word is kept.
        let said = model.withoutFillers(raw, among: languages)
        let tidy: @Sendable (String, DictationLanguage, Bool) async -> String? = { text, language, first in
            tidyOn ? try? await OnDeviceAI.tidy(text, keeping: protected, british: british, before: first ? before : nil, language: language) : nil
        }
        let yes = await Tidy.dictation(
            said, words: words, snippets: snippets, british: british, languages: languages, last: last, style: style, before: before,
            edit: { _ in change.text },
            fix: { text, language in fixOn ? try? await OnDeviceAI.fixSelfCorrection(in: text, keeping: triggers, language: language) : nil },
            tidy: tidy)
        let no = await Tidy.dictation(
            said, words: words, snippets: snippets, british: british, languages: languages, last: last, style: style, before: before,
            edit: { _ in nil }, fix: { _, _ in nil },
            tidy: { text, language, first in
                guard let tidied = await tidy(text, language, first), SpokenEdit.keepsEveryWord(of: text, in: tidied) else { return nil }
                return tidied
            })
        return (yes, no)
    }

    /// The main language of a dictation in more than one, for a short one next (SPEC.md 4.14).
    private func noteLanguage(of raw: String) {
        guard languages.list.count > 1,
              let main = LanguageMix.main(of: LanguageMix.parts(of: raw, among: languages, last: lastLanguage)) else { return }
        lastLanguage = main
    }

    /// Hebrew among other languages (SPEC.md 4.14): Hebrew's model beside Parakeet's, downloaded the
    /// first time, for the sentences Parakeet can't make out. Dictation works meanwhile; until it's
    /// ready, those stay as Parakeet wrote them. Both take about 320 MB together (measured on a Mac),
    /// and Hebrew's is let go if iOS runs short of memory, then got ready again when a dictation needs it,
    /// but not time after time (`HebrewBeside`). `wanted`: false after a dictation with nothing for it to hear.
    private func prepareHebrewToo(wanted: Bool = true) {
        guard languages.hebrewToo, !preparingHebrew, neuralEngineReady,
              hebrewBeside.shouldPrepare(downloaded: hebrew.isDownloaded, wanted: wanted) else { return }
        preparingHebrew = true
        Task {
            guard await !hebrew.isReady() else {
                preparingHebrew = false
                return
            }
            if !hebrew.isDownloaded {
                trace("downloading Hebrew's model, \(hebrew.downloaded.formatted(.byteCount(style: .file))) so far")
            }
            let watch = Task {
                while !Task.isCancelled, !hebrew.isDownloaded {
                    hebrewPercent = Int(Double(hebrew.downloaded) / Double(HebrewModel.size) * 100)
                    try? await Task.sleep(for: .seconds(1))
                }
            }
            let began = ContinuousClock.now
            do {
                try await hebrew.prepare()
                trace("Hebrew model ready beside Parakeet, in \(seconds(.now - began))")
            } catch {
                trace("Hebrew model didn't get ready beside Parakeet: \(error.localizedDescription)")
            }
            watch.cancel()
            hebrewPercent = nil
            preparingHebrew = false
            // Unticked meanwhile.
            if !languages.hebrewToo { await hebrew.unload() }
        }
    }

    /// Yes or No on Home, after Talk: the choice is shown and copied.
    func answerEdit(_ yes: Bool) {
        guard let question = editQuestion else { return }
        editQuestion = nil
        let (text, _) = question.answer(yes)
        trace("spoken edit: \(yes ? "yes" : "no")")
        if yes {
            if !text.isEmpty {
                recent.add(text)
                defaults.set(recent.items, forKey: "recent")
            }
            store?.saveLast(text)
        }
        if text.isEmpty {
            lastText = nil
            note = "Deleted. It\u{2019}s still in Recent."
        } else {
            lastText = text
            note = "Copied"
            UIPasteboard.general.string = text
        }
    }

    private func readStats() { figures = store?.stats().figures(at: .now) ?? [] }

    func copy(_ text: String) { UIPasteboard.general.string = text }

    // MARK: Telling the keyboard

    private func publish(ring: Bool = true) {
        island.show(IslandGlance(session: session, phase: flow.phase, since: recordingSince))
        guard let store else { return }
        var status = PhoneStatus()
        status.session = sessionOn
        status.phase = flow.phase
        status.recording = recording
        // The keyboard says to wait only when a dictation really would.
        status.preparing = canTalk ? nil : preparing
        status.heartbeat = .now
        status.result = result
        status.command = command && flow.phase != .idle ? true : nil
        status.ai = aiAvailable
        status.live = flow.phase != .idle ? liveText : nil
        status.heard = flow.phase != .idle ? heardWords : nil
        status.sounds = makesSounds
        status.whisper = sessionOn && isWhispering ? true : nil
        status.whisperHeard = whisperHeardAt
        store.save(status)
        if ring { Bell.ring(Bell.toKeyboard) }
    }

    /// While getting ready, listening or writing (SPEC.md 9.1). Only works with the app on screen.
    private func keepScreenOn() {
        UIApplication.shared.isIdleTimerDisabled = ScreenAwake.inApp(gettingReady: preparing != nil, phase: flow.phase)
    }

    /// What the app and keyboard did and when, never the words, to paste to Vesper's maker (SPEC.md 9.6).
    func copyTimings() {
        let info = Bundle.main.infoDictionary
        let version = Feedback.version(info?["CFBundleShortVersionString"] as? String, build: info?["CFBundleVersion"] as? String)
        let used = PreparedCopies.spaceUsed(by: .homeDirectory).formatted(.byteCount(style: .file))
        let copies = PreparedCopies.size(in: .cachesDirectory).formatted(.byteCount(style: .file))
        let about = "Vesper \(version), iOS \(UIDevice.current.systemVersion), \(freeSpace) free, "
            + "\(used) used by Vesper (\(copies) of it prepared copies of the model)"
            + PreparedCopies.biggest(in: .homeDirectory).map { "\n\($0.size.formatted(.byteCount(style: .file))) \($0.name)" }.joined()
        UIPasteboard.general.string = store?.timings(about: about) ?? about
    }

    /// iOS may clear the copy it prepared for the chip when space runs low, so the trace says how much there is.
    private var freeSpace: String {
        let values = try? URL.homeDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        guard let bytes = values?.volumeAvailableCapacityForImportantUsage else { return "unknown space" }
        return bytes.formatted(.byteCount(style: .file))
    }

    /// How much more memory iOS lets Vesper use before closing it.
    private var freeMemory: String { Int64(os_proc_available_memory()).formatted(.byteCount(style: .memory)) }

    private func trace(_ event: String) {
        log.info("\(event, privacy: .public)")
        store?.trace(event, from: "app")
    }
}
