#if KEYBOARD_MIC
import Observation
import os
import UIKit
import VesperCore
import VesperSpeech
import WebKit

/// Listening in the keyboard (SPEC.md 9.8): a test, only in the VesperPhoneTest build and never in
/// the App Store's. A hidden page has the microphone, and the speech model runs in the keyboard.
/// Whatever goes wrong, the mic goes back to opening the app.
@MainActor
@Observable
final class KeyboardEarModel {
    private(set) var phase = KeyboardEar.Phase.off
    /// On, but the app hasn't finished getting the model ready for this build, so the bar says to
    /// leave the app open: it says Ready sooner, on the main processor (18 Dec 2026).
    private(set) var waitsForApp = false

    /// The finished dictation, or what went wrong.
    @ObservationIgnored var wrote: (Dictation) -> Void = { _ in }
    @ObservationIgnored var failed: (String) -> Void = { _ in }
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var heardWords: (String) -> Void = { _ in }
    @ObservationIgnored var trace: (String) -> Void = { _ in }

    /// One for as long as iOS keeps the keyboard running, though it's opened many times.
    private static var transcriber: Transcriber?
    private static var loadedModel: String?
    private static var loading: Task<Bool, Never>?
    /// Something went wrong in this keyboard, so the app does the listening.
    private static var broken = false
    private static var note = KeyboardEarNote(build: "")

    @ObservationIgnored private let page = EarPage()
    @ObservationIgnored private var settings: KeyboardEarSettings?
    @ObservationIgnored private var samples: [Float] = []
    @ObservationIgnored private var sampleRate = 16_000.0
    /// For the bars.
    @ObservationIgnored private var meter = SoundMeter()
    var sound: SoundTail { meter.tail }
    /// How it's written, which can be changed while you talk (SPEC.md 4.7).
    @ObservationIgnored var tone = Tone.polished
    @ObservationIgnored private var ahead: ReadAhead?
    @ObservationIgnored private var tapped = ContinuousClock.now
    /// Counts dictations, so a late answer about an old one is ignored.
    @ObservationIgnored private var turn = 0
    /// Whisper for the keyboard's own dictations (SPEC.md 3.4). There's no session, so it lasts
    /// until the keyboard's put away. And when Automatic heard one, for "Heard you whisper".
    @ObservationIgnored private var whisper = WhisperSession()
    @ObservationIgnored private(set) var whisperHeard: Date?
    var whisperOn: Bool { whisper.isOn(whisperMode) }
    private var whisperMode: WhisperMode { WhisperMode.saved(settings?.whisperMode?.rawValue, oldSwitch: settings?.whisper == true) }
    /// Where the page goes, if the keyboard may listen by itself.
    @ObservationIgnored private weak var home: UIView?
    /// Ready to listen, or getting ready.
    @ObservationIgnored private var isUp = false
    @ObservationIgnored private var opening: Task<Void, Never>?

    /// The keyboard's memory is limited, so recordings are too.
    private static let longest = 180.0
    private static let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    private static let modelFolder = Shared.store?.folder.appending(path: "Models", directoryHint: .isDirectory)

    init() {
        page.heard = { [weak self] in self?.heard($0, rate: $1) }
        page.failed = { [weak self] in self?.pageFailed($0) }
    }

    // MARK: The keyboard opening and closing

    func appeared(in view: UIView, fullAccess: Bool) {
        settings = fullAccess ? Shared.store?.earSettings() : nil
        // Words added on the keyboard that the app hasn't seen yet.
        settings?.words += Shared.store?.addedWords() ?? []
        // Unless it's still loading from the last time it was open, which isn't a crash.
        if Self.loading == nil {
            Self.note = (fullAccess ? Shared.store?.earNote() : nil) ?? KeyboardEarNote(build: Self.build)
            Self.note.opened(build: Self.build, at: .now)
        }
        home = nil
        waitsForApp = false
        guard let settings, settings.on, !Self.broken else { return set(.off) }
        // Hebrew's own model is only ever the app's (SPEC.md 4.14), so with Hebrew ticked the app listens.
        guard !SpokenLanguages(saved: settings.languages).contains(.hebrew) else { return set(.off) }
        // Anything but English alone, only Ultra (SPEC.md 4.14): the app shares it once it's ready.
        guard let model = settings.model, model == SpeechModel(rawValue: model)?.used(for: SpokenLanguages(saved: settings.languages)).rawValue else {
            waitsForApp = true
            return set(.off)
        }
        save()
        guard !Self.note.isOff(at: .now) else { return trace("ear: off for now, as iOS closed the keyboard \(Self.note.closedMidway) times") }
        guard settings.readyIn == Self.build else {
            waitsForApp = true
            return trace("ear: the app hasn't got the model ready yet")
        }
        home = view
    }

    /// What the app is doing, as often as the keyboard looks. While it has the microphone, it does
    /// the listening, and the keyboard stays small: iOS closed it twice when it got ready to as well
    /// (8 Dec 2026).
    func follow(_ app: KeyboardState) {
        guard let home, phase != .listening, phase != .writing else { return }
        if app == .needsApp, !isUp { getUp(in: home) }
        if app != .needsApp, isUp { lieDown() }
    }

    private func lieDown() {
        isUp = false
        opening?.cancel()
        page.close()
        set(.off)
    }

    private func getUp(in view: UIView) {
        isUp = true
        guard hasRoom() else { return }
        set(isPrepared ? .ready : .gettingReady)
        // Once the keyboard has finished opening.
        opening = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            page.open(in: view, trace: trace)
            // The first time since an update takes minutes, so it's not left until you talk.
            if !isPrepared, await load(), phase == .gettingReady { set(.ready) }
        }
    }

    /// If not, the app does the listening until the keyboard is next opened.
    private func hasRoom() -> Bool {
        if KeyboardEar.hasRoom(os_proc_available_memory(), modelLoaded: Self.transcriber != nil) { return true }
        trace("ear: not enough memory. \(Self.freeMemory)")
        home = nil
        lieDown()
        return false
    }

    func disappeared() {
        home = nil
        if phase == .listening { trace("ear: the keyboard closed, recording thrown away") }
        turn += 1
        letGo()
        Self.note.stopped()
        save()
        whisper = WhisperSession()
        whisperHeard = nil
        // The model stays loaded: loading it each time left less memory every time.
        lieDown()
    }

    /// The Whisper button tapped on or off, until the keyboard's put away.
    func chooseWhisper(_ on: Bool) {
        whisper.choose(on)
        trace("ear: whisper \(on ? "on" : "off"), tapped")
        changed()
    }

    /// A word was added to the dictionary, or taken out.
    func learn(_ word: WordEntry) { settings?.words.append(word) }
    func unlearn(_ word: WordEntry) { settings?.words.removeAll { $0 == word } }

    // MARK: Listening

    func start(tone: Tone, before: String?) {
        guard phase == .ready, let settings else { return }
        self.tone = tone
        turn += 1
        meter = SoundMeter(recording: Int64(Date.now.timeIntervalSince1970 * 1000))
        tapped = .now
        samples = []
        set(.listening)
        // The model is read while you talk too.
        Self.note.started()
        save()
        let turn = turn
        Task { await page.start() }
        Task {
            // No sound at all: something is wrong, so leave it to the app.
            try? await Task.sleep(for: .seconds(6))
            if turn == self.turn, phase == .listening, samples.isEmpty { pageFailed("no sound") }
        }
        Task { _ = await load() }
        let british = settings.british
        let languages = SpokenLanguages(saved: settings.languages)
        // Apple's model only in one language it knows (SPEC.md 4.14): this test keyboard doesn't ask
        // about each part of a dictation in more than one, as the app does.
        let asked = languages.only.flatMap { $0.isTidiedByAI ? $0 : nil }
        let (fixOn, tidyOn) = (settings.fixCorrections && asked != nil, settings.aiTidy && asked != nil)
        if tidyOn { OnDeviceAI.warmUpTidy(british: british, language: asked ?? .english) }
        let model = SpeechModel(rawValue: settings.model ?? "") ?? .ultra
        let (words, snippets) = (settings.words, settings.snippets)
        let ahead = ReadAhead(
            fix: fixOn, tidy: tidyOn, british: british, before: before, triggers: snippets.map(\.trigger),
            protected: tidyOn ? AITidy.protected(snippets: snippets, words: words, british: british) : [],
            language: asked ?? .english,
            write: { [weak self] raw, fix, tidy in
                let style = await self?.tone.style ?? tone.style
                return await Tidy.dictation(
                    model.withoutFillers(raw, among: languages), words: words, snippets: snippets, british: british, languages: languages,
                    style: style, before: before, edit: { _ in nil }, fix: { text, _ in await fix(text) }, tidy: { text, _, _ in await tidy(text) })
            })
        self.ahead = ahead
        ahead.start(
            sampleRate: sampleRate, asks: OnDeviceAI.isAvailable && (tidyOn || fixOn),
            heard: { [weak self] from in
                guard let self, from < self.samples.count else { return [] }
                return Array(self.samples[from...])
            },
            read: { [weak self] samples in
                guard let self, Self.loading == nil, Self.transcriber != nil else { return nil }
                return try? await self.read(samples)
            },
            show: { [weak self] raw in
                guard let self, self.turn == turn, self.phase == .listening else { return }
                let dictation = Tidy.dictation(
                    model.withoutFillers(raw, among: languages), words: words, snippets: snippets, british: british, languages: languages,
                    style: self.tone.style, before: before)
                self.heardWords(Listening.lastWords(of: dictation.text))
            })
    }

    func finish() {
        guard phase == .listening, let ahead else { return }
        set(.writing)
        ahead.stop()
        let turn = turn
        let ticked = ContinuousClock.now
        Task {
            await page.stop()
            let samples = samples
            let spoken = Double(samples.count) / sampleRate
            guard turn == self.turn else { return }
            guard await load() else {
                if turn == self.turn { wentWrong("the model didn't load") }
                return
            }
            await ahead.lastReading()
            guard let raw = try? await read(samples) else {
                if turn == self.turn { wentWrong("couldn't read it") }
                return
            }
            let read = ContinuousClock.now
            let (dictation, report) = await ahead.finish(raw)
            // In Recent even if the keyboard closed before it could be typed.
            if !dictation.text.isEmpty {
                Shared.store?.saveLast(dictation.text)
                Shared.store?.addWritten(dictation.text)
                let model = SpeechModel(rawValue: settings?.model ?? "") ?? .ultra
                Shared.store?.count(model.withoutFillers(raw, among: SpokenLanguages(saved: settings?.languages)), seconds: spoken, at: .now)
            }
            guard turn == self.turn else { return trace("ear: written after the keyboard closed, so only in Recent") }
            Self.note.worked()
            save()
            letGo()
            set(.ready)
            _ = hasRoom()
            wrote(dictation)
            trace("ear: \(Self.seconds(spoken)) of speech, read in \(Self.seconds(read - ticked)), AI took \(Self.seconds(.now - read)), \(report.pieces) pieces, \(report.early) done early, \(report.changed) changed, \(report.late) not done\(report.problem.map { ", problem: \($0)" } ?? ""). \(Self.freeMemory)")
        }
    }

    func cancel() {
        guard phase == .listening else { return }
        turn += 1
        Self.note.stopped()
        save()
        letGo()
        set(.ready)
        trace("ear: thrown away")
    }

    private func letGo() {
        ahead?.stop()
        ahead = nil
        samples = []
        Task { await page.stop() }
    }

    private func heard(_ new: [Float], rate: Double) {
        guard phase == .listening else {
            // The last of it, after the tick.
            if phase == .writing { samples += new }
            return
        }
        if samples.isEmpty { trace("ear: first sound \(Self.seconds(.now - tapped)) after the tap, at \(Int(rate)) Hz") }
        sampleRate = rate
        samples += new
        meter.hear(new, rate: rate)
        if Double(samples.count) / rate > Self.longest {
            trace("ear: longest recording")
            finish()
        }
    }

    // MARK: The speech model

    private var isPrepared: Bool { Self.note.prepared != nil && Self.note.prepared == settings?.model }

    private func load() async -> Bool {
        if Self.transcriber != nil, Self.loading == nil, Self.loadedModel == settings?.model { return true }
        guard let name = settings?.model, let model = SpeechModel(rawValue: name), let folder = Self.modelFolder else { return false }
        // Marked even when an earlier opening of the keyboard began the loading, as closing it unmarked it.
        Self.note.started()
        save()
        let loading = Self.loading ?? startLoading(model, from: folder)
        let loaded = await loading.value
        if loaded { Self.note.loaded(name) }
        if phase != .listening, phase != .writing { Self.note.stopped() }
        save()
        if !loaded, phase == .gettingReady { set(.off) }
        return loaded
    }

    private func startLoading(_ model: SpeechModel, from folder: URL) -> Task<Bool, Never> {
        trace("ear: loading the model. \(Self.freeMemory)")
        let began = ContinuousClock.now
        let transcriber = Transcriber(folder: folder)
        let loading = Task { () -> Bool in
            // Set here, so it's done before anyone waiting for it carries on.
            defer { Self.loading = nil }
            do {
                try await transcriber.prepare(model)
                Self.transcriber = transcriber
                Self.loadedModel = model.rawValue
                trace("ear: model loaded in \(Self.seconds(.now - began)). \(Self.freeMemory)")
                return true
            } catch {
                trace("ear: model failed after \(Self.seconds(.now - began)): \(error)")
                return false
            }
        }
        Self.loading = loading
        return loading
    }

    private func read(_ samples: [Float]) async throws -> String {
        guard let transcriber = Self.transcriber, let settings, let model = SpeechModel(rawValue: settings.model ?? "") else { throw CancellationError() }
        // Whisper (SPEC.md 3.4): the start of the recording can hold the start sound, so it's left out when judging.
        let (on, listens, rate, turn) = (whisperOn, whisper.listens(whisperMode), sampleRate, turn)
        let (audio, heard) = await Task.detached { () -> ([Float], Bool) in
            let after = Int(Loudness.startSound * rate)
            let heard = !on && listens && WhisperEar.hears(Array(samples.dropFirst(after)), sampleRate: rate)
            guard on || heard else { return (samples, false) }
            return (Loudness.boosted(samples, maxGain: Loudness.whisperGain, after: after), heard)
        }.value
        // On for the rest of the time the keyboard's open, as in a session.
        if heard, turn == self.turn, whisper.heardAWhisper(whisperMode) {
            whisperHeard = .now
            trace("ear: heard a whisper")
            changed()
        }
        return try await transcriber.transcribe(audio, sampleRate: sampleRate, model: model)
    }

    // MARK: Going wrong

    private func pageFailed(_ why: String) {
        guard phase == .listening else {
            trace("ear: page problem: \(why)")
            return
        }
        wentWrong(why)
    }

    /// From now on, until iOS closes the keyboard, the mic opens the app.
    private func wentWrong(_ why: String) {
        trace("ear: went wrong: \(why). \(Self.freeMemory)")
        turn += 1
        Self.broken = true
        home = nil
        Self.note.stopped()
        save()
        letGo()
        lieDown()
        failed("That didn't work here. Tap the mic to use the Vesper app instead.")
    }

    private func set(_ new: KeyboardEar.Phase) {
        guard new != phase else { return }
        phase = new
        changed()
    }

    private func save() { if settings != nil { Shared.store?.save(Self.note) } }

    private static func seconds(_ duration: Duration) -> String { seconds(duration / .seconds(1)) }
    private static func seconds(_ seconds: Double) -> String { String(format: "%.2f seconds", seconds) }
    private static var freeMemory: String { "\(os_proc_available_memory() / 1_048_576) MB free" }
}

/// A tiny page that can't be seen, which iOS lets use the microphone where a keyboard can't. It's
/// all in this file and never goes online.
@MainActor
private final class EarPage: NSObject, WKUIDelegate, WKNavigationDelegate {
    var heard: ([Float], Double) -> Void = { _, _ in }
    var failed: (String) -> Void = { _ in }

    private var web: WKWebView?
    private var isReady = false
    private var id = 0
    private var isOn = false
    private var trace: (String) -> Void = { _ in }
    private var opened = ContinuousClock.now

    func open(in view: UIView, trace: @escaping (String) -> Void) {
        self.trace = trace
        guard web == nil else { return }
        opened = .now
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.userContentController.add(Messages(self), name: "ear")
        // iOS gives the microphone only to a page that's on screen, so it is, just.
        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 2, height: 2), configuration: configuration)
        web.alpha = 0.02
        web.isUserInteractionEnabled = false
        web.isAccessibilityElement = false
        web.accessibilityElementsHidden = true
        web.uiDelegate = self
        web.navigationDelegate = self
        view.addSubview(web)
        self.web = web
        load()
    }

    /// The microphone needs a secure address; this one can't exist, so nothing can be fetched from it.
    private func load() { web?.loadHTMLString(Self.html, baseURL: URL(string: "https://vesper.invalid")) }

    func close() {
        web?.setMicrophoneCaptureState(.none)
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "ear")
        web?.removeFromSuperview()
        web = nil
        isReady = false
        isOn = false
    }

    func start() async {
        id += 1
        isOn = true
        let id = id
        for _ in 0..<60 where !isReady { try? await Task.sleep(for: .milliseconds(50)) }
        guard id == self.id, isOn else { return }
        guard isReady, let web else { return failed("the page didn't open") }
        _ = try? await web.callAsyncJavaScript("return start(id)", arguments: ["id": id], contentWorld: .page)
    }

    /// Waits for the last of the sound.
    func stop() async {
        guard isOn else { return }
        isOn = false
        _ = try? await web?.callAsyncJavaScript("return stop()", contentWorld: .page)
    }

    fileprivate func received(_ body: Any) {
        guard let message = body as? [String: Any], message["id"] as? Int == id else { return }
        if let problem = message["problem"] as? String { return failed(problem) }
        if let sound = message["sound"] as? String, let samples = KeyboardEarSound.samples(sound), let rate = message["rate"] as? Double, rate > 0 {
            heard(samples, rate)
        }
    }

    // Vesper has the microphone already, or the page would be refused it.
    func webView(
        _ webView: WKWebView, decideMediaCapturePermissionsFor origin: WKSecurityOrigin, initiatedBy frame: WKFrameInfo, type: WKMediaCaptureType
    ) async -> WKPermissionDecision {
        type == .microphone ? .grant : .deny
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isReady = true
        trace("ear: page ready in \(String(format: "%.2f", (ContinuousClock.now - opened) / .seconds(1))) seconds")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        isReady = false
        failed("iOS closed the page")
        load()
    }

    /// So the page doesn't keep this alive.
    private final class Messages: NSObject, WKScriptMessageHandler {
        private weak var page: EarPage?
        init(_ page: EarPage) { self.page = page }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            page?.received(message.body)
        }
    }

    private static let html = """
        <!doctype html>
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'">
        <script>
        let now = 0, stream, context, node
        const send = message => window.webkit.messageHandlers.ear.postMessage(message)
        function close() {
          if (node) { node.onaudioprocess = null; node.disconnect(); node = null }
          if (stream) { stream.getTracks().forEach(track => track.stop()); stream = null }
          if (context) { context.close(); context = null }
        }
        async function start(id) {
          close()
          now = id
          try {
            const mic = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } })
            if (now !== id) { mic.getTracks().forEach(track => track.stop()); return }
            stream = mic
            mic.getTracks().forEach(track => track.onended = () => { if (now === id) send({ id, problem: 'the microphone was taken' }) })
            context = new AudioContext({ sampleRate: 16000 })
            const rate = context.sampleRate
            node = context.createScriptProcessor(1024, 1, 1)
            node.onaudioprocess = event => {
              const sound = event.inputBuffer.getChannelData(0)
              const small = new Int16Array(sound.length)
              for (let i = 0; i < sound.length; i++) small[i] = Math.max(-32768, Math.min(32767, sound[i] * 32768))
              send({ id, rate, sound: btoa(String.fromCharCode.apply(null, new Uint8Array(small.buffer))) })
            }
            context.createMediaStreamSource(mic).connect(node)
            node.connect(context.destination)
            await context.resume()
          } catch (error) { if (now === id) send({ id, problem: error.name + ': ' + error.message }) }
        }
        async function stop() {
          // The sound still on its way. Another recording may have started by then.
          const id = now
          if (node) await new Promise(done => setTimeout(done, 100))
          if (now !== id) return
          now = 0
          close()
        }
        </script>
        """
}
#endif
