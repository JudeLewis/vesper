import Foundation
import Testing
@testable import VesperCore

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func status(session: Bool = true, phase: DictationPhase = .idle, heartbeat: Date = now, preparing: Int? = nil) -> PhoneStatus {
    var status = PhoneStatus()
    status.session = session
    status.phase = phase
    status.heartbeat = heartbeat
    status.preparing = preparing
    return status
}

@Suite("9.2 The Vesper keyboard")
struct KeyboardStateTests {
    @Test func withoutFullAccessItCanOnlyExplain() {
        #expect(KeyboardLink.state(of: status(), now: now, fullAccess: false) == .needsFullAccess)
        #expect(KeyboardLink.tap(in: .needsFullAccess) == .nothing)
    }

    @Test func followsWhatTheAppIsDoing() {
        #expect(KeyboardLink.state(of: status(), now: now, fullAccess: true) == .ready(preparing: nil))
        #expect(KeyboardLink.state(of: status(phase: .recording), now: now, fullAccess: true) == .listening)
        #expect(KeyboardLink.state(of: status(phase: .transcribing), now: now, fullAccess: true) == .writing(preparing: nil))
    }

    @Test func showsTheModelGettingReady() {
        #expect(KeyboardLink.state(of: status(preparing: 42), now: now, fullAccess: true) == .ready(preparing: 42))
        #expect(KeyboardLink.state(of: status(phase: .transcribing, preparing: 42), now: now, fullAccess: true) == .writing(preparing: 42))
    }
}

@Suite("9.1 The Vesper app: getting ready")
struct AppGettingReadyTests {
    /// After an update nothing downloads, and the speech library's number jumps back: so getting
    /// ready for the chip claims no download and shows no number.
    @Test func gettingReadyNeitherClaimsADownloadNorShowsANumber() {
        let stage = AppGettingReady.stage(downloaded: nil, of: 632_314_500)
        #expect(stage == .gettingReady)
        for line in [HomePage.status(problem: false, gettingReady: true), AppGettingReady.title(stage), ReadyWait.why(.tuneIn, retrying: false)] {
            #expect(!line.localizedCaseInsensitiveContains("download"))
            #expect(!line.contains("%"))
        }
    }

    /// A download is counted from the files on the phone, and says so (17 Dec 2026: one sat at
    /// "Tuning in" for 18 minutes, stopped at 91%).
    @Test func aDownloadSaysHowFarItsGot() {
        #expect(AppGettingReady.stage(downloaded: 0, of: 632_314_500) == .downloading(percent: 0, retrying: false))
        #expect(AppGettingReady.stage(downloaded: 567_489_536, of: 632_314_500) == .downloading(percent: 89, retrying: false))
        // Never 100% before the last file is in, nor more with leftovers counted.
        #expect(AppGettingReady.stage(downloaded: 632_314_500, of: 632_314_500) == .downloading(percent: 99, retrying: false))
        #expect(AppGettingReady.stage(downloaded: 900_000_000, of: 632_314_500) == .downloading(percent: 99, retrying: false))
        #expect(AppGettingReady.stage(downloaded: 5, of: 0) == .downloading(percent: 0, retrying: false))
        let downloading = AppGettingReady.stage(downloaded: 10, of: 100)
        #expect(AppGettingReady.title(downloading) == "Downloading the voice model")
        #expect(ReadyWait.why(.download, retrying: false).contains("Wi-Fi"))
        #expect(ReadyWait.why(.download, retrying: true).contains("Trying again"))
        #expect(HomePage.status(problem: false, gettingReady: true, downloading: true) == "Downloading")
        #expect(HomePage.status(problem: true, gettingReady: true, downloading: true) == "Needs a hand")
        #expect(HomePage.status(problem: false, gettingReady: false, downloading: true) == "Ready")
    }

    /// It's tried a few times, waiting longer each time, before asking for help.
    @Test func aStoppedDownloadIsTriedAgain() {
        #expect(AppGettingReady.retryWaits.count == 3)
        #expect(AppGettingReady.retryWaits == AppGettingReady.retryWaits.sorted())
        #expect(AppGettingReady.stuck.contains("Try again"))
        // Wi-Fi only when it's the download that stopped.
        #expect(AppGettingReady.problem(downloaded: false) == AppGettingReady.stuck)
        #expect(!AppGettingReady.problem(downloaded: true).contains("Wi-Fi"))
        #expect(AppGettingReady.problem(downloaded: true).contains("Try again"))
    }

    /// With the model's files on the phone you can jump back and talk at once, and the recording waits
    /// for the model (31 Dec 2026). Not when the words would wait minutes, or might never come.
    @Test func youCanTalkWhileTheModelGetsReady() {
        func canTalk(ready: Bool = false, downloaded: Bool = true, standIn: Bool = true, retried: Bool = false, problem: Bool = false) -> Bool {
            AppGettingReady.canTalk(ready: ready, downloadedAtStart: downloaded, hasStandIn: standIn, retried: retried, problem: problem)
        }
        #expect(canTalk())
        #expect(canTalk(ready: true, downloaded: false, standIn: false, retried: true), "once it's ready, however it got there")
        #expect(!canTalk(downloaded: false), "it's downloading")
        #expect(!canTalk(standIn: false), "Hebrew alone has nothing to use meanwhile")
        #expect(!canTalk(retried: true), "it didn't load the first time")
        #expect(!canTalk(ready: true, problem: true), "it couldn't get ready")
    }

    /// The download is counted from the files, partial ones too, and what a stopped one leaves
    /// is found to delete.
    @Test func theDownloadIsCountedFromItsFiles() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: "model-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? files.removeItem(at: folder) }
        #expect(ModelFiles.downloaded(in: folder) == 0, "nothing there yet")
        let inside = folder.appending(path: "Encoder.mlmodelc", directoryHint: .isDirectory)
        try files.createDirectory(at: inside, withIntermediateDirectories: true)
        try Data(count: 1_000).write(to: inside.appending(path: "weight.bin"))
        try Data(count: 500).write(to: folder.appending(path: "Decoder.partial"))
        try Data(count: 40).write(to: folder.appending(path: "Decoder.partial.etag"))
        #expect(ModelFiles.downloaded(in: folder) == 1_500)
        let leftovers = ModelFiles.leftovers(in: folder).map(\.lastPathComponent).sorted()
        #expect(leftovers == ["Decoder.partial", "Decoder.partial.etag"])
    }

    /// A downloaded model is loaded from its files, so a load that fails never deletes them and
    /// downloads 600 MB again (19 Dec 2026). Only the try after the last wait checks them.
    @Test func onlyTheLastTryChecksTheFiles() {
        let tries = 0...AppGettingReady.retryWaits.count
        #expect(tries.filter(AppGettingReady.isLastTry) == [AppGettingReady.retryWaits.count])
    }

    /// A new copy shows the card on its very first open, so it mustn't say it's only after an update.
    @Test func theCardCoversTheFirstOpen() {
        #expect(ReadyWait.why(.tuneIn, retrying: false).contains("the first time"))
    }

    /// The card and the keyboard say to wait until it says Ready; with the keyboard's session
    /// on, the line must still say the mic is ready.
    @Test func withTheKeyboardOnItStillSaysReady() {
        for ready in MicReady.allCases { #expect(ready.homeLine.hasPrefix("Mic ready")) }
    }
}

@Suite("9.1 The Vesper app: waiting for the voice model")
struct ReadyWaitTests {
    /// One bar for the whole wait: the download, then tuning in, and full only once it's ready.
    /// It never goes back, and never sits at 99% (21 Dec 2026: the old card did, for minutes).
    @Test func theBarKeepsGoingAndNeverGoesBack() {
        let total: Int64 = 632_314_500
        var last = -1.0
        // Downloading, then tuning in for a minute, taking longer than expected.
        for bytes in stride(from: Int64(0), through: total, by: Int(total / 20)) {
            let card = ReadyWait.card(downloads: true, downloaded: bytes, total: total, bytesPerSecond: 5_000_000, tuningIn: 0, expected: 20)
            #expect(card.fraction >= last)
            #expect(card.fraction <= ReadyWait.downloadShare)
            last = card.fraction
        }
        for second in stride(from: 0.0, through: 60, by: 1) {
            let card = ReadyWait.card(downloads: true, downloaded: nil, total: total, bytesPerSecond: nil, tuningIn: second, expected: 20)
            #expect(card.fraction >= last, "never back, at \(second) seconds")
            #expect(card.fraction < 1, "never full before it's ready")
            last = card.fraction
        }
        // Still moving well past the time expected.
        #expect(ReadyWait.tuneInFraction(60, expected: 20) > ReadyWait.tuneInFraction(50, expected: 20))
        #expect(ReadyWait.tuneInFraction(20, expected: 20) == 0.9)
        #expect(ReadyWait.readyCard(downloads: true).fraction == 1)
        // Never behind what was shown before.
        let ahead = ReadyWait.card(downloads: true, downloaded: nil, total: total, bytesPerSecond: nil, tuningIn: 30, expected: 20)
        let behind = ReadyWait.card(downloads: true, downloaded: 100, total: total, bytesPerSecond: nil, tuningIn: 0, expected: 20)
        #expect(ReadyWait.onward(behind, after: ahead).fraction == ahead.fraction)
        #expect(ReadyWait.onward(ahead, after: behind).fraction == ahead.fraction)
        #expect(ReadyWait.readyCard(downloads: true).timeLeft == "Ready")
        // Without a download, tuning in has the whole bar.
        #expect(ReadyWait.fraction(step: .tuneIn, downloads: false, downloaded: 0, tuningIn: 10, expected: 20) == 0.45)
    }

    /// The time left errs long, so it's done early: rounded up, and tuning in expected to take half
    /// as long again as last time.
    @Test func theTimeLeftErrsLong() {
        #expect(ReadyWait.expected(last: nil) == 20)
        #expect(ReadyWait.expected(last: 12) == 18)
        #expect(ReadyWait.expected(last: 2) == 10, "never under 10 seconds")
        #expect(ReadyWait.timeLeft(nil, step: .download, tuningIn: 0, expected: 20) == "Working out how long\u{2026}")
        #expect(ReadyWait.timeLeft(45, step: .download, tuningIn: 0, expected: 20) == "Less than a minute left")
        #expect(ReadyWait.timeLeft(61, step: .download, tuningIn: 0, expected: 20) == "About 2 minutes left")
        #expect(ReadyWait.timeLeft(60, step: .download, tuningIn: 0, expected: 20) == "About a minute left")
        // 300 MB left at 2 MB a second, then 20 seconds tuning in: 170 seconds, so 3 minutes.
        let card = ReadyWait.card(downloads: true, downloaded: 332_314_500, total: 632_314_500, bytesPerSecond: 2_000_000, tuningIn: 0, expected: 20)
        #expect(card.timeLeft == "About 3 minutes left")
        // Tuning in: almost ready near the end, and honest once it's taking much longer.
        #expect(ReadyWait.timeLeft(ReadyWait.secondsLeft(step: .tuneIn, remaining: 0, bytesPerSecond: nil, tuningIn: 10, expected: 20), step: .tuneIn, tuningIn: 10, expected: 20) == "Almost ready")
        #expect(ReadyWait.timeLeft(-5, step: .tuneIn, tuningIn: 25, expected: 20) == "Almost ready")
        #expect(ReadyWait.timeLeft(-25, step: .tuneIn, tuningIn: 45, expected: 20) == "Taking longer than usual")
        // Not "Almost ready" for minutes when a long wait is expected.
        #expect(ReadyWait.timeLeft(-20, step: .tuneIn, tuningIn: 200, expected: 180) == "Taking longer than usual")
        #expect(ReadyWait.timeLeft(0, step: .ready, tuningIn: 0, expected: 20) == "Ready")
    }

    /// The speed is smoothed, and isn't trusted until it has looked a few times.
    @Test func theSpeedIsSmoothed() {
        var speed = DownloadSpeed()
        speed.add(0, at: 0)
        speed.add(2_000_000, at: 1)
        speed.add(4_000_000, at: 2)
        #expect(speed.bytesPerSecond == nil, "too soon to tell")
        speed.add(6_000_000, at: 3)
        #expect(speed.bytesPerSecond == 2_000_000)
        // One slow second moves it only a little.
        speed.add(6_000_000, at: 4)
        let slowed = try? #require(speed.bytesPerSecond)
        #expect((slowed ?? 0) > 1_500_000)
        // Going back (a file put right) counts as nothing, not less than nothing.
        speed.add(1_000_000, at: 5)
        #expect((speed.bytesPerSecond ?? -1) >= 0)
        // The seconds before the first bytes, while the file list is fetched, don't count.
        var late = DownloadSpeed()
        late.add(0, at: 0)
        late.add(0, at: 1)
        late.add(5_000_000, at: 2)
        late.add(10_000_000, at: 3)
        late.add(15_000_000, at: 4)
        #expect(late.bytesPerSecond == 5_000_000)
    }

    /// The steps are ticked off, with no download step when there's nothing to download, and each
    /// step says why it's waiting.
    @Test func theStepsSayWhereItIsAndWhy() {
        #expect(ReadyWait.steps(downloads: true, step: .download).map(\.mark) == [.now, .toCome, .toCome])
        #expect(ReadyWait.steps(downloads: true, step: .tuneIn).map(\.mark) == [.done, .now, .toCome])
        #expect(ReadyWait.steps(downloads: true, step: .ready).map(\.mark) == [.done, .done, .done])
        #expect(ReadyWait.steps(downloads: false, step: .tuneIn).map(\.name) == ["Tune in", "Ready"])
        #expect(ReadyWait.why(.download, retrying: false).contains("600 MB"))
        #expect(ReadyWait.why(.download, retrying: false, megabytes: 900).contains("900 MB"))
        #expect(ReadyWait.why(.download, retrying: true).contains("Trying again"))
        #expect(ReadyWait.why(.tuneIn, retrying: false).contains("the first time and after updates"))
        for step in [ReadyWait.Step.download, .tuneIn, .ready] {
            #expect(!ReadyWait.why(step, retrying: false).contains("\u{2014}"))
        }
        // No card for a normal open, and no sound for a short wait.
        #expect(ReadyWait.cardAfter >= 1)
        #expect(ReadyWait.soundAfter > ReadyWait.cardAfter)
    }
}

@Suite("9.1 The Vesper app: Home")
struct HomePageTests {
    @Test func saysHelloByTheTimeOfDay() {
        for hour in 5...11 { #expect(HomePage.greeting(hour: hour) == "Good morning", "at \(hour)") }
        for hour in 12...17 { #expect(HomePage.greeting(hour: hour) == "Good afternoon", "at \(hour)") }
        for hour in Array(18...23) + Array(0...4) { #expect(HomePage.greeting(hour: hour) == "Good evening", "at \(hour)") }
    }

    @Test func onlyReadyWhenItIs() {
        #expect(HomePage.status(problem: false, gettingReady: false) == "Ready")
        #expect(HomePage.status(problem: false, gettingReady: true) == "Tuning in")
        #expect(HomePage.status(problem: true, gettingReady: false) == "Needs a hand")
        #expect(HomePage.status(problem: true, gettingReady: true) == "Needs a hand")
    }

    @Test func theNewestWordsComeFirst() {
        #expect(HomePage.newestWords(["Aoife", "MacBook", "payslip", "Siobhan"]) == ["Siobhan", "payslip", "MacBook"])
        #expect(HomePage.newestWords(["Aoife", ""]) == ["Aoife"])
        #expect(HomePage.newestWords(["Siobhan", "Aoife", "Siobhan"]) == ["Siobhan", "Aoife"], "heard two ways")
        #expect(HomePage.newestWords([]) == [])
    }
}

@Suite("9.1 The Vesper app: Apple Intelligence")
struct AppleIntelligenceTests {
    @Test func theIPhone15ProWasTheFirstThatCanRunIt() {
        for machine in ["iPhone16,1", "iPhone16,2", "iPhone17,1", "iPhone17,5", "iPhone18,3", "iPhone20,1"] {
            #expect(AppleIntelligence.canRun(machine: machine), "\(machine)")
        }
        // iPhone 15 and 15 Plus, 14 Pro, 13, SE, an iPad, a Mac, nothing.
        for machine in ["iPhone15,4", "iPhone15,5", "iPhone15,2", "iPhone14,5", "iPhone14,6", "iPad16,3", "arm64", "iPhone", ""] {
            #expect(!AppleIntelligence.canRun(machine: machine), "\(machine)")
        }
    }

    @Test func beforeIOS26TheIPhoneDecides() {
        #expect(AppleIntelligence.stateBeforeIOS26(machine: "iPhone16,1") == .needsUpdate)
        #expect(AppleIntelligence.stateBeforeIOS26(machine: "iPhone15,4") == .cantRun)
    }

    @Test func onlyACardWhenThereIsSomethingToSay() {
        #expect(AppleIntelligence.notice(for: .on) == nil)
        #expect(AppleIntelligence.notice(for: .unavailable) == nil, "no reason to give")
        for state in [AIState.cantRun, .turnedOff, .needsUpdate, .gettingReady] {
            let notice = AppleIntelligence.notice(for: state)
            #expect(notice?.title.isEmpty == false, "\(state)")
            #expect(notice?.body.isEmpty == false, "\(state)")
        }
    }

    @Test func anOlderIPhoneIsToldWhatNeedsANewerOne() throws {
        let notice = try #require(AppleIntelligence.notice(for: .cantRun))
        #expect(notice.body.contains("iPhone 15 Pro or newer"))
        #expect(notice.body.contains("still types everything you say"))
        #expect(notice.explains && notice.canHide)
        #expect(AppleIntelligence.settingsNote(for: .cantRun)?.contains("iPhone 15 Pro or newer") == true)
        #expect(!AppleIntelligence.works.isEmpty && !AppleIntelligence.needsIt.isEmpty)
    }

    @Test func turnedOffSaysWhereToTurnItOn() throws {
        let notice = try #require(AppleIntelligence.notice(for: .turnedOff))
        #expect(notice.steps.contains("Tap Apple Intelligence & Siri."))
        #expect(!notice.explains)
    }

    @Test func gotItHidesTheCardUntilTheReasonChanges() {
        #expect(AppleIntelligence.showsNotice(.cantRun, hidden: nil))
        #expect(!AppleIntelligence.showsNotice(.cantRun, hidden: "cantRun"))
        #expect(AppleIntelligence.showsNotice(.turnedOff, hidden: "cantRun"), "a new reason")
        #expect(!AppleIntelligence.showsNotice(.on, hidden: nil))
        #expect(!AppleIntelligence.showsNotice(.unavailable, hidden: nil))
        // Downloading can't be hidden: it goes by itself.
        #expect(AppleIntelligence.showsNotice(.gettingReady, hidden: "gettingReady"))
    }

    @Test func theSwitchesSayWhyTheyAreOff() {
        #expect(AppleIntelligence.settingsLine(for: .on) == nil)
        for state in AIState.allCases where state != .on {
            #expect(AppleIntelligence.settingsLine(for: state)?.isEmpty == false, "\(state)")
        }
        #expect(AppleIntelligence.settingsNote(for: .turnedOff) == nil)
    }
}

@Suite("9.1 The Vesper app: the screen stays on")
struct AppScreenAwakeTests {
    @Test func theAppKeepsItOnWhileGettingReadyListeningOrWriting() {
        #expect(ScreenAwake.inApp(gettingReady: true, phase: .idle))
        #expect(ScreenAwake.inApp(gettingReady: false, phase: .recording))
        #expect(ScreenAwake.inApp(gettingReady: false, phase: .transcribing))
        #expect(!ScreenAwake.inApp(gettingReady: false, phase: .idle))
    }
}

@Suite("9.4 Talking from the keyboard: the screen stays on")
struct KeyboardScreenAwakeTests {
    @Test func theKeyboardKeepsItOnWhileListeningOrWriting() {
        #expect(ScreenAwake.inKeyboard(.listening, onScreen: true))
        #expect(ScreenAwake.inKeyboard(.writing(preparing: nil), onScreen: true))
        #expect(ScreenAwake.inKeyboard(.writing(preparing: 42), onScreen: true))
        #expect(!ScreenAwake.inKeyboard(.ready(preparing: nil), onScreen: true))
        #expect(!ScreenAwake.inKeyboard(.needsApp, onScreen: true))
        #expect(!ScreenAwake.inKeyboard(.needsFullAccess, onScreen: true))
    }

    @Test func notOnceTheKeyboardHasClosed() {
        #expect(!ScreenAwake.inKeyboard(.listening, onScreen: false))
        #expect(!ScreenAwake.inKeyboard(.writing(preparing: nil), onScreen: false))
    }
}

@Suite("9.3 Keyboard sessions")
struct PhoneSessionTests {
    @Test func noSessionMeansOpeningTheApp() {
        #expect(KeyboardLink.state(of: nil, now: now, fullAccess: true) == .needsApp)
        #expect(KeyboardLink.state(of: status(session: false), now: now, fullAccess: true) == .needsApp)
        #expect(KeyboardLink.tap(in: .needsApp) == .openApp)
    }

    @Test func aQuietAppCountsAsClosed() {
        let recent = now.addingTimeInterval(-(KeyboardLink.aliveFor - 1))
        let stale = now.addingTimeInterval(-KeyboardLink.aliveFor)
        #expect(KeyboardLink.state(of: status(heartbeat: recent), now: now, fullAccess: true) == .ready(preparing: nil))
        #expect(KeyboardLink.state(of: status(heartbeat: stale), now: now, fullAccess: true) == .needsApp)
        // Even mid-dictation: if the app has gone, nothing more is coming.
        #expect(KeyboardLink.state(of: status(phase: .recording, heartbeat: stale), now: now, fullAccess: true) == .needsApp)
    }

    @Test func theHeartbeatIsWellInsideTheLimit() {
        #expect(KeyboardLink.heartbeatEvery * 2 < KeyboardLink.aliveFor)
    }

    @Test func theAppSpotsTheStartLink() {
        #expect(KeyboardLink.isStart(KeyboardLink.startURL))
        #expect(KeyboardLink.isStart(URL(string: "murmur://start?from=keyboard")!))
        #expect(!KeyboardLink.isStart(URL(string: "murmur://other")!))
        #expect(!KeyboardLink.isStart(URL(string: "https://start")!))
    }

    @Test func theKeyboardCanTurnTheMicOffWhenIdle() {
        #expect(KeyboardLink.canTurnOff(in: .ready(preparing: nil)))
        #expect(KeyboardLink.canTurnOff(in: .ready(preparing: 40)))
        #expect(!KeyboardLink.canTurnOff(in: .listening))
        #expect(!KeyboardLink.canTurnOff(in: .writing(preparing: nil)))
        #expect(!KeyboardLink.canTurnOff(in: .needsApp))
        #expect(!KeyboardLink.canTurnOff(in: .needsFullAccess))

        // Not a dictation request: the flow ignores it, and nothing is waited for.
        var flow = DictationFlow()
        #expect(flow.handle(.turnOff) == .nothing)
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 5, kind: .start), recording: nil)
        wait.sent(KeyboardRequest(id: 6, kind: .turnOff), recording: 5)
        #expect(wait.deliver(PhoneResult(id: 5, text: "Hi.")) == .nothing)
    }

    @Test func endsTenMinutesAfterTheLastDictation() {
        var session = PhoneSession()
        #expect(!session.isOn)
        #expect(!session.shouldEnd(at: now, phase: .idle))

        session.start(at: now)
        #expect(session.isOn)
        #expect(!session.shouldEnd(at: now.addingTimeInterval(599), phase: .idle))
        #expect(session.shouldEnd(at: now.addingTimeInterval(600), phase: .idle))

        session.used(at: now.addingTimeInterval(300))
        #expect(!session.shouldEnd(at: now.addingTimeInterval(600), phase: .idle))
        #expect(session.endsAt == now.addingTimeInterval(900))
    }

    @Test func neverEndsMidDictation() {
        var session = PhoneSession()
        session.start(at: now)
        let late = now.addingTimeInterval(3600)
        #expect(!session.shouldEnd(at: late, phase: .recording))
        #expect(!session.shouldEnd(at: late, phase: .transcribing))
        #expect(session.shouldEnd(at: late, phase: .idle))
    }

    @Test func aNewCopyKeepsTheMicReadyForTenMinutes() {
        #expect(MicReady(saved: nil) == .tenMinutes)
        #expect(MicReady(saved: "something old") == .tenMinutes)
        #expect(MicReady(saved: "oneHour") == .oneHour)
        #expect(MicReady.standard.limit == 600)
        #expect(PhoneSession().keepFor == 600)
    }

    @Test func anHourIsAnHourAfterTheLastDictation() throws {
        var session = PhoneSession(keepFor: try #require(MicReady.oneHour.limit))
        session.start(at: now)
        #expect(!session.shouldEnd(at: now.addingTimeInterval(3599), phase: .idle))
        #expect(session.shouldEnd(at: now.addingTimeInterval(3600), phase: .idle))
        session.used(at: now.addingTimeInterval(1800))
        #expect(session.endsAt == now.addingTimeInterval(5400))
    }

    @Test func untilItsTurnedOffItNeverEndsByItself() {
        var session = PhoneSession(keepFor: MicReady.untilOff.limit)
        session.start(at: now)
        #expect(session.isOn)
        #expect(session.endsAt == nil)
        #expect(!session.shouldEnd(at: now.addingTimeInterval(7 * 24 * 3600), phase: .idle))
        session.end()
        #expect(!session.isOn)
    }

    /// A shorter choice counts from the last dictation, so it can end a session at once.
    @Test func aNewChoiceCountsFromTheLastDictation() {
        var session = PhoneSession(keepFor: MicReady.oneHour.limit)
        session.start(at: now)
        session.used(at: now.addingTimeInterval(300))
        session.keepFor = MicReady.tenMinutes.limit
        #expect(!session.shouldEnd(at: now.addingTimeInterval(899), phase: .idle))
        #expect(session.shouldEnd(at: now.addingTimeInterval(900), phase: .idle))
    }

    @Test func theWordsMatchTheChoice() {
        #expect(Set(MicReady.allCases.map(\.name)).count == MicReady.allCases.count)
        #expect(!MicReady.untilOff.homeLine.contains("minutes"))
        #expect(!MicReady.untilOff.firstRunLine.contains("next"))
        #expect(MicReady.oneHour.firstRunLine.contains("hour"))
    }

    @Test func usingItWhileOffDoesNotTurnItOn() {
        var session = PhoneSession()
        session.used(at: now)
        #expect(!session.isOn)
        session.start(at: now)
        session.end()
        #expect(!session.isOn)
        #expect(session.endsAt == nil)
    }
}

@Suite("9.4 Talking from the keyboard")
struct KeyboardTalkTests {
    @Test func talkStartsAndStops() {
        #expect(KeyboardLink.tap(in: .ready(preparing: nil)) == .send(.start))
        #expect(KeyboardLink.tap(in: .ready(preparing: 10)) == .send(.start))
        #expect(KeyboardLink.tap(in: .listening) == .send(.stop))
        #expect(KeyboardLink.tap(in: .writing(preparing: nil)) == .nothing)
    }

    @Test func theAppOnlyStartsWhenIdleAndOnlyStopsWhenListening() {
        var flow = DictationFlow()
        #expect(flow.handle(.stop) == .nothing)
        #expect(flow.handle(.start) == .startRecording)
        #expect(flow.handle(.start) == .nothing)
        #expect(flow.handle(.stop) == .stopAndTranscribe)
        #expect(flow.handle(.stop) == .nothing)
        #expect(flow.handle(.start) == .nothing)
        flow.finished()
        #expect(flow.handle(.start) == .startRecording)
        #expect(flow.handle(.cancel) == .cancelRecording)
        #expect(flow.phase == .idle)
        #expect(flow.handle(.cancel) == .nothing)
    }

    @Test func onlyTheKeyboardThatAskedTypesTheText() {
        let result = PhoneResult(id: 7, text: "Hello there.")
        #expect(KeyboardLink.delivery(of: result, waitingFor: 7) == .type("Hello there.", pressEnter: false))
        #expect(KeyboardLink.delivery(of: result, waitingFor: 8) == .nothing)
        #expect(KeyboardLink.delivery(of: result, waitingFor: nil) == .nothing)
        #expect(KeyboardLink.delivery(of: nil, waitingFor: 7) == .nothing)
    }

    @Test func silenceAndProblemsShowANote() {
        #expect(KeyboardLink.delivery(of: PhoneResult(id: 7, text: ""), waitingFor: 7) == .note("Didn't catch that. Try again?"))
        let failed = PhoneResult(id: 7, text: "", problem: "Couldn't write that.")
        #expect(KeyboardLink.delivery(of: failed, waitingFor: 7) == .note("Couldn't write that."))
    }

    @Test func spacesAroundTheText() {
        #expect(Tidy.forInsertion("Hello.", after: nil) == "Hello. ")
        #expect(Tidy.forInsertion("Hello.", after: "") == "Hello. ")
        #expect(Tidy.forInsertion("Hello.", after: "Hi. ") == "Hello. ")
        #expect(Tidy.forInsertion("Hello.", after: "Line\n") == "Hello. ")
        #expect(Tidy.forInsertion("Hello.", after: "Hi.") == " Hello. ")
        #expect(Tidy.forInsertion("", after: "Hi.") == "")
        #expect(Tidy.forInsertion("Hello.", after: "word") == " Hello. ")
        #expect(Tidy.forInsertion("Hello.", after: "on 5") == " Hello. ")
        #expect(Tidy.forInsertion("Hello.", after: "(see)") == " Hello. ")
        #expect(Tidy.forInsertion("Hello.", after: "\u{201C}quoted\u{201D}") == " Hello. ")
    }

    @Test func noSpaceAfterSomethingThatOpens() {
        for opening in ["(", "[", "\u{201C}", "\u{2018}", "@", "#", "/", "\"", "-"] {
            #expect(Tidy.forInsertion("Hello.", after: "x " + opening) == "Hello. ", "after \(opening)")
        }
    }

    @Test func theKeyboardTypesWhatItAskedForOnce() {
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 5, kind: .start), recording: nil)
        #expect(wait.deliver(PhoneResult(id: 4, text: "Old.")) == .nothing)
        #expect(wait.deliver(PhoneResult(id: 5, text: "New.")) == .type("New.", pressEnter: false))
        #expect(wait.deliver(PhoneResult(id: 5, text: "New.")) == .nothing)
    }

    @Test func closingTheKeyboardMeansTextIsNotTypedLater() {
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 5, kind: .start), recording: nil)
        wait.keyboardClosed()
        #expect(wait.deliver(PhoneResult(id: 5, text: "Hello.")) == .nothing)
    }

    @Test func stopFromAReopenedKeyboardStillTypes() {
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 9, kind: .stop), recording: 5)
        #expect(wait.deliver(PhoneResult(id: 5, text: "Hello.")) == .type("Hello.", pressEnter: false))

        // The app's own recordings (0) are never typed by the keyboard.
        wait.sent(KeyboardRequest(id: 10, kind: .stop), recording: 0)
        #expect(wait.deliver(PhoneResult(id: 0, text: "Mine.")) == .nothing)
    }

    @Test func cancelForgetsTheDictation() {
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 5, kind: .start), recording: nil)
        wait.sent(KeyboardRequest(id: 6, kind: .cancel), recording: 5)
        #expect(wait.deliver(PhoneResult(id: 5, text: "")) == .nothing)
    }

    @Test func eachRequestIsAnsweredOnceEvenIfTheClockGoesBack() {
        #expect(!KeyboardLink.isNew(nil, lastAnswered: 0))
        #expect(KeyboardLink.isNew(KeyboardRequest(id: 100, kind: .start), lastAnswered: 0))
        #expect(!KeyboardLink.isNew(KeyboardRequest(id: 100, kind: .start), lastAnswered: 100))
        #expect(KeyboardLink.isNew(KeyboardRequest(id: 50, kind: .stop), lastAnswered: 100))
    }

    @Test func requestIDsRiseWithTime() {
        let first = KeyboardRequest.newID(at: now)
        #expect(KeyboardRequest.newID(at: now.addingTimeInterval(0.01)) > first)
    }
}

@Suite("9.6 The phone's trace")
struct LinkStoreTests {
    private func store() throws -> LinkStore {
        let folder = FileManager.default.temporaryDirectory.appending(path: "murmur-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return LinkStore(folder: folder)
    }

    @Test func theLastDictationIsKeptForTheAgainKey() throws {
        let store = try store()
        #expect(store.last() == nil)
        store.saveLast("Hello there.")
        store.saveLast("See you at six.")
        #expect(store.last() == "See you at six.")
    }

    @Test func statusAndRequestRoundTrip() throws {
        let store = try store()
        #expect(store.status() == nil)
        #expect(store.request() == nil)

        var sent = status(phase: .recording, preparing: 50)
        sent.recording = 12
        sent.result = PhoneResult(id: 11, text: "Hi.", problem: nil)
        store.save(sent)
        #expect(store.status() == sent)

        store.save(KeyboardRequest(id: 12, kind: .stop))
        #expect(store.request() == KeyboardRequest(id: 12, kind: .stop))
    }

    /// scripts/app-store-pictures.sh stands in for the app by writing status.json itself, in
    /// this shape (dates as seconds since 2001). If PhoneStatus changes, change the script too.
    @Test func thePictureScriptsStatusReads() throws {
        let store = try store()
        let file = store.folder.appending(path: "status.json")
        try Data(#"{"session": true, "phase": "recording", "recording": 7, "ai": true, "heartbeat": 786000000.5}"#.utf8).write(to: file)
        let listening = try #require(store.status())
        #expect(listening.session && listening.phase == .recording && listening.recording == 7 && listening.ai == true)
        #expect(listening.heartbeat == Date(timeIntervalSinceReferenceDate: 786000000.5))

        try Data(#"{"session": true, "phase": "idle", "recording": 7, "ai": true, "heartbeat": 786000001, "result": {"id": 7, "text": "Hi."}}"#.utf8).write(to: file)
        #expect(try #require(store.status()).result == PhoneResult(id: 7, text: "Hi.", problem: nil))
    }

    @Test func aBrokenFileReadsAsNothing() throws {
        let store = try store()
        try Data("not json".utf8).write(to: store.folder.appending(path: "status.json"))
        #expect(store.status() == nil)
    }

    @Test func traceKeepsTheLastLinesWithTimes() throws {
        var text = ""
        for number in 1...(Trace.limit + 5) {
            text = Trace.adding("event \(number)", at: now, to: text)
        }
        let lines = text.split(separator: "\n")
        #expect(lines.count == Trace.limit)
        #expect(lines.first?.hasSuffix(" event 6") == true)
        #expect(lines.last?.hasSuffix(" event \(Trace.limit + 5)") == true)
        #expect(lines.last?.hasPrefix("2027-01-15T") == true)
    }

    /// Copy timings (31 Dec 2026): both traces under their names, after what the app and phone are.
    @Test func copyTimingsHasBothTraces() throws {
        let store = try store()
        store.trace("app opened", from: "app", at: now)
        let text = store.timings(about: "Vesper 1.3, iOS 27.2")
        #expect(text.hasPrefix("Vesper 1.3, iOS 27.2\n\n[app]\n2027-01-15T"))
        #expect(text.contains(" app opened\n\n[keyboard]\nnothing yet"))
    }

    @Test func eachSideHasItsOwnTraceFile() throws {
        let store = try store()
        store.trace("sent start", from: "keyboard", at: now)
        store.trace("started listening", from: "app", at: now)
        let keyboard = try String(contentsOf: store.folder.appending(path: "trace-keyboard.txt"), encoding: .utf8)
        #expect(keyboard.contains("sent start"))
        #expect(!keyboard.contains("started listening"))
    }
}

@Suite("9.7 Command Mode from the keyboard")
struct KeyboardCommandTests {
    @Test func sparklesShowsOnlyWhenADictationCouldStartAndAppleIntelligenceIsOn() {
        #expect(KeyboardLink.showsCommand(in: .ready(preparing: nil), ai: true))
        #expect(KeyboardLink.showsCommand(in: .ready(preparing: 40), ai: true))
        #expect(!KeyboardLink.showsCommand(in: .ready(preparing: nil), ai: false))
        #expect(!KeyboardLink.showsCommand(in: .needsApp, ai: true))
        #expect(!KeyboardLink.showsCommand(in: .listening, ai: true))
        #expect(!KeyboardLink.showsCommand(in: .writing(preparing: nil), ai: true))
    }

    @Test func aCommandStartsARecordingLikeTalk() {
        var flow = DictationFlow()
        #expect(flow.handle(.command) == .startRecording)
        #expect(flow.handle(.command) == .nothing)
        #expect(flow.handle(.stop) == .stopAndTranscribe)
    }

    @Test func theKeyboardThatAskedTypesTheAnswerOverTheSelection() {
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 7, kind: .command, selection: "send it friday"), recording: nil)
        #expect(wait.deliver(PhoneResult(id: 7, text: "Could you send it on Friday?", replacesSelection: true))
            == .replace("Could you send it on Friday?"))
        #expect(wait.deliver(PhoneResult(id: 7, text: "Again", replacesSelection: true)) == .nothing)
    }

    @Test func withNothingSelectedTheAnswerIsTypedLikeADictation() {
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 8, kind: .command), recording: nil)
        #expect(wait.deliver(PhoneResult(id: 8, text: "No thanks, I'll pass.")) == .type("No thanks, I'll pass.", pressEnter: false))
    }

    @Test func aProblemIsShownNotTyped() {
        var wait = KeyboardWait()
        wait.sent(KeyboardRequest(id: 9, kind: .command), recording: nil)
        #expect(wait.deliver(PhoneResult(id: 9, text: "", problem: "Apple Intelligence is busy. Try again in a moment."))
            == .note("Apple Intelligence is busy. Try again in a moment."))
    }

    @Test func undoPutsTheSelectedTextBack() {
        var last = LastTyped()
        last.typed("Could you send it on Friday?", replacing: "send it friday")
        #expect(last.undo(before: "Hi. Could you send it on Friday?")
            == LastTyped.Undo(delete: 28, retype: "send it friday"))
        #expect(last.undo(before: "Hi. Could you send it on Friday?") == nil)
    }

    @Test func anOrdinaryDictationAfterACommandHasNothingToPutBack() {
        var last = LastTyped()
        last.typed("Better.", replacing: "worse")
        last.typed("Hello. ")
        #expect(last.undo(before: "Hello. ") == LastTyped.Undo(delete: 7, retype: ""))
    }

    @Test func requestsAndResultsSurviveTheSharedFile() throws {
        let request = KeyboardRequest(id: 1, kind: .command, tone: .relaxed, selection: "hi")
        #expect(try JSONDecoder().decode(KeyboardRequest.self, from: JSONEncoder().encode(request)) == request)
        // Files written by the last version, without the new fields, still read.
        let old = #"{"id":2,"kind":"start"}"#
        #expect(try JSONDecoder().decode(KeyboardRequest.self, from: Data(old.utf8)).selection == nil)
    }
}

@Suite("9.4 Talking from the keyboard: Type as I speak")
struct KeyboardLiveTests {
    @Test func typesNewWordsAndCorrectsTheEnd() {
        var live = KeyboardLive()
        #expect(live.show("Hello", recording: 1, before: "") == LiveEdit(delete: 0, type: "Hello"))
        #expect(live.show("Hello there", recording: 1, before: "Hello") == LiveEdit(delete: 0, type: " there"))
        #expect(live.show("Hello there, Sam", recording: 1, before: "Hello there") == LiveEdit(delete: 0, type: ", Sam"))
        #expect(live.show("Hello there, Sam.", recording: 1, before: "Hello there, Sam")?.type == ".")
        #expect(live.typedSome(of: 1))
    }

    @Test func stopsForGoodIfTheCursorMoved() {
        var live = KeyboardLive()
        _ = live.show("Hello", recording: 1, before: "")
        #expect(live.show("Hello there", recording: 1, before: "Somewhere else") == nil)
        #expect(live.stopped)
        #expect(live.show("Hello there friend", recording: 1, before: "Hello") == nil)
    }

    @Test func aShortContextFromTheAppStillCounts() {
        var live = KeyboardLive()
        _ = live.show("One. Two three", recording: 1, before: "")
        #expect(live.show("One. Two three four", recording: 1, before: "Two three") != nil)
    }

    @Test func aTinyMatchingContextIsNotEnoughButNothingSharedIs() {
        var live = KeyboardLive()
        _ = live.show("Hello", recording: 1, before: "")
        #expect(live.show("Hello there", recording: 1, before: "o") == nil)
        var other = KeyboardLive()
        _ = other.show("Hi\nSam", recording: 1, before: "")
        #expect(other.show("Hi\nSam is", recording: 1, before: "Sam") != nil)
        var blind = KeyboardLive()
        _ = blind.show("Hello", recording: 1, before: "")
        #expect(blind.show("Hello there", recording: 1, before: nil) != nil)
    }

    @Test func theFinishedTextMayChangeALot() {
        var live = KeyboardLive()
        let long = String(repeating: "word ", count: 80)
        _ = live.show(long, recording: 1, before: "")
        #expect(live.show("Short.", recording: 1, before: long, final: true)?.delete == long.count)
    }

    @Test func aNewRecordingStartsAfresh() {
        var live = KeyboardLive()
        _ = live.show("Hello", recording: 1, before: "")
        _ = live.show("x", recording: 1, before: "nope")
        #expect(live.show("Hi", recording: 2, before: "") == LiveEdit(delete: 0, type: "Hi"))
    }

    @Test func theRequestKeepsOnlyTheEndOfTheTextBefore() {
        let request = KeyboardRequest(id: 1, kind: .start, before: String(repeating: "a", count: 500))
        #expect(request.before?.count == 300)
    }
}

@Suite("9.2 The Vesper keyboard: letters")
struct LetterKeysTests {
    @Test func shiftGivesOneCapital() {
        var keys = LetterKeys()
        keys.tapShift(at: now)
        #expect(keys.shift == .once)
        #expect(keys.type("h") == "H")
        #expect(keys.type("i") == "i")
        #expect(keys.shift == .off)
    }

    @Test func shiftTappedTwiceQuicklyIsCapsLock() {
        var keys = LetterKeys()
        keys.tapShift(at: now)
        keys.tapShift(at: now.addingTimeInterval(0.2))
        #expect(keys.shift == .locked)
        #expect(keys.type("n") == "N")
        #expect(keys.type("h") == "H")
        keys.textChanged(before: "the NH", capitals: .sentences)
        #expect(keys.shift == .locked, "caps lock stays on while typing")
        keys.tapShift(at: now.addingTimeInterval(5))
        #expect(keys.shift == .off)
        keys.tapShift(at: now.addingTimeInterval(5.2))
        #expect(keys.shift == .once, "the tap that ended caps lock doesn't start a double tap")
    }

    @Test func shiftTappedSlowlyTurnsOnAndOff() {
        var keys = LetterKeys()
        keys.tapShift(at: now)
        keys.tapShift(at: now.addingTimeInterval(1))
        #expect(keys.shift == .off)
    }

    @Test func aCapitalByItselfAtTheStartOfASentence() {
        #expect(LetterKeys.wantsCapital(before: nil, capitals: .sentences))
        #expect(LetterKeys.wantsCapital(before: "", capitals: .sentences))
        #expect(LetterKeys.wantsCapital(before: "Hi there. ", capitals: .sentences))
        #expect(LetterKeys.wantsCapital(before: "Really? ", capitals: .sentences))
        #expect(LetterKeys.wantsCapital(before: "Dear Sam,\n", capitals: .sentences))
        #expect(!LetterKeys.wantsCapital(before: "Hi there.", capitals: .sentences), "not until a space")
        #expect(!LetterKeys.wantsCapital(before: "Hi there ", capitals: .sentences))
        #expect(!LetterKeys.wantsCapital(before: "Hi th", capitals: .sentences))
    }

    @Test func followsWhatTheTextBoxAsksFor() {
        #expect(!LetterKeys.wantsCapital(before: "", capitals: .none), "email and web address boxes")
        #expect(LetterKeys.wantsCapital(before: "Sam ", capitals: .words))
        #expect(!LetterKeys.wantsCapital(before: "Sam L", capitals: .words))
        #expect(LetterKeys.wantsCapital(before: "ABC", capitals: .all))
    }

    @Test func typingSetsTheNextCapital() {
        var keys = LetterKeys()
        keys.textChanged(before: "", capitals: .sentences)
        #expect(keys.type("s") == "S")
        keys.textChanged(before: "S", capitals: .sentences)
        #expect(keys.type("o") == "o")
        keys.textChanged(before: "So. ", capitals: .sentences)
        #expect(keys.shift == .once)
        keys.tapShift(at: now)
        #expect(keys.type("a") == "a", "shift tapped off overrules the capital")
    }
}

@Suite("9.1 The Vesper app: try again")
struct UnsentTests {
    @Test func offeredForADay() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(!Unsent.offer(savedAt: nil, now: now))
        #expect(Unsent.offer(savedAt: now.addingTimeInterval(-60), now: now))
        #expect(Unsent.offer(savedAt: now.addingTimeInterval(-23 * 3600), now: now))
        #expect(!Unsent.offer(savedAt: now.addingTimeInterval(-25 * 3600), now: now))
        // A clock put back: not offered for ever.
        #expect(!Unsent.offer(savedAt: now.addingTimeInterval(3600), now: now))
    }

    @Test func theRecordingComesBackAsItWasSaved() throws {
        let samples: [Float] = [0, 0.5, -0.5, 1, -1, 0.25]
        let read = try #require(Unsent.samples(fromWav: KeptRecordings.wav(samples, sampleRate: 48_000)))
        #expect(read.sampleRate == 48_000)
        #expect(read.samples.count == samples.count)
        for (back, sent) in zip(read.samples, samples) { #expect(abs(back - sent) < 0.001) }
        #expect(Unsent.samples(fromWav: Data("not a recording".utf8)) == nil)
    }

    @Test func savedLoadedAndRemoved() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "unsent-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(Unsent.load(from: folder) == nil)
        Unsent.save([0.1, 0.2, 0.3], sampleRate: 16_000, in: folder)
        let saved = try #require(Unsent.savedAt(in: folder))
        let loaded = try #require(Unsent.load(from: folder, now: saved))
        #expect(loaded.samples.count == 3 && loaded.sampleRate == 16_000)
        // A day later it's gone.
        #expect(Unsent.load(from: folder, now: saved.addingTimeInterval(Unsent.keepFor + 1)) == nil)
        #expect(Unsent.savedAt(in: folder) == nil)
        Unsent.save([0.1], sampleRate: 16_000, in: folder)
        Unsent.remove(from: folder)
        #expect(Unsent.savedAt(in: folder) == nil)
    }
}
