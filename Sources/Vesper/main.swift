import AppKit
import VesperCore
import VesperSpeech

// Test mode, for checking the model without speaking:
//   Vesper --transcribe recording.wav [--exact | --ultra] [--whisper] [--email] [--ignore-quieter] [--listen-for "Siobhan,Vesper"] [--language en,fr,he]
//   (--language takes the languages you speak; he alone uses Hebrew's own model. Which language each
//   part was found to be in goes to the error stream.)
// prints the text that would have been pasted (quieter voices left out, as in
// the app's settings, and laid out as an email with --email), then quits.
// Anything but English alone uses Ultra (SPEC.md 4.14).
if let index = CommandLine.arguments.firstIndex(of: "--transcribe"), index + 1 < CommandLine.arguments.count {
    let url = URL(fileURLWithPath: CommandLine.arguments[index + 1])
    let languages = Settings.languages
    let model = (CommandLine.arguments.contains("--exact") ? SpeechModel.exact : CommandLine.arguments.contains("--ultra") ? .ultra : .tidy).used(for: languages)
    Task {
        do {
            Settings.registerDefaults()
            var samples = try Transcriber.samples(fromFile: url)
            if CommandLine.arguments.contains("--whisper") { samples = Loudness.boosted(samples, maxGain: Loudness.whisperGain) }
            if languages.hebrewOnly {
                // Its own model, downloaded the first time (about 900 MB).
                let raw = try await HebrewTranscriber(models: Settings.modelsFolder).transcribe(samples, sampleRate: 16_000)
                print(Tidy.dictation(raw, words: Settings.words(), snippets: Settings.snippets, british: Settings.british, languages: languages).text)
                exit(0)
            }
            let transcriber = Transcriber()
            if let list = CommandLine.arguments.firstIndex(of: "--listen-for"), list + 1 < CommandLine.arguments.count {
                let wanted = CommandLine.arguments[list + 1].split(separator: ",").map(String.init)
                if await !transcriber.listen(for: wanted) { FileHandle.standardError.write(Data("Couldn't listen for those.\n".utf8)) }
            }
            let heard = try await transcriber.heard(samples, sampleRate: 16_000, model: model)
            let quiet = Settings.ignoreQuieterVoices || CommandLine.arguments.contains("--ignore-quieter")
            let kept = quiet ? QuietVoices.keep(heard.words) : heard.words
            var said = kept.count == heard.words.count ? heard.text : kept.map(\.text).joined(separator: " ")
            if languages.hebrewToo {
                // The sentences Ultra wasn't sure of, heard again by Hebrew's model (SPEC.md 4.14).
                let rewritten = await HebrewTranscriber(models: Settings.modelsFolder).rewrite(kept, in: samples, sampleRate: 16_000, loading: true)
                said = rewritten.text
                FileHandle.standardError.write(Data("Heard again by Hebrew's model: \(rewritten.count) part\(rewritten.count == 1 ? "" : "s")\n".utf8))
            }
            let raw = model.withoutFillers(said, among: languages)
            if languages.list.count > 1 {
                let parts = LanguageMix.parts(of: raw, among: languages).map { "\($0.language.id) (\(LanguageMix.words(in: $0.text)) words)" }
                FileHandle.standardError.write(Data("Parts: \(parts.joined(separator: ", "))\n".utf8))
            }
            if kept.count < heard.words.count {
                let left = heard.words.filter { word in !kept.contains { $0.start == word.start } }.map(\.text)
                FileHandle.standardError.write(Data("Left out: \(left.joined(separator: " "))\n".utf8))
            }
            let email = CommandLine.arguments.contains("--email")
            print(Tidy.dictation(raw, words: Settings.words(), snippets: Settings.snippets, british: Settings.british, languages: languages, email: email).text)
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
    dispatchMain()
}

// Test mode for Whisper mode's Automatic (SPEC.md 3.4), without a microphone:
//   Vesper --whispering recording.wav
// plays the recording to the whisper check half a second at a time and prints what it made of
// it each time: speech heard, the share of it that hummed like a voice, and whether it's a whisper.
if let index = CommandLine.arguments.firstIndex(of: "--whispering"), index + 1 < CommandLine.arguments.count {
    do {
        let samples = try Transcriber.samples(fromFile: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
        var ear = WhisperEar(sampleRate: 16_000)
        let started = Date()
        for start in stride(from: 0, to: samples.count, by: 8_000) {
            ear.hear(samples[start..<min(samples.count, start + 8_000)])
            let at = Double(min(samples.count, start + 8_000)) / 16_000
            print(String(format: "%5.1fs  speech %4.1fs  hums %3.0f%%  %@", at, ear.speechSeconds, ear.humming * 100,
                         ear.isWhispering ? "Whispering" : "-"))
        }
        let length = Double(samples.count) / 16_000
        print(String(format: "%@ (%.0f ms for %.1f seconds of sound)", ear.isWhispering ? "Whispering" : "Not whispering",
                     Date().timeIntervalSince(started) * 1000, length))
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
        exit(1)
    }
}

// Test mode for the text before the cursor (SPEC.md 4.12): after 2 seconds, what Vesper can
// read in the app in front, and whether it counts as the middle of a sentence.
//   Vesper --before
if CommandLine.arguments.contains("--before") {
    Thread.sleep(forTimeInterval: 2)
    let front = NSWorkspace.shared.frontmostApplication
    let app = front?.bundleIdentifier ?? "?"
    let before = Selection.textBeforeCursor(in: front?.processIdentifier)
    print("App: \(app). Allowed to read: \(AXIsProcessTrusted()). Read: \(before.map { "\"\($0.suffix(60))\"" } ?? "nothing"). Mid-sentence: \(BeforeCursor.isMidSentence(before))")
    exit(0)
}

// Test mode for Type as I speak (SPEC.md 2.9), without speaking or typing:
//   Vesper --live recording.wav
// plays the recording through it a second at a time and prints what would be
// on screen after each second, then the finished text and the text from reading it all at once.
if let index = CommandLine.arguments.firstIndex(of: "--live"), index + 1 < CommandLine.arguments.count {
    let url = URL(fileURLWithPath: CommandLine.arguments[index + 1])
    Task {
        do {
            Settings.registerDefaults()
            let samples = try Transcriber.samples(fromFile: url)
            let transcriber = Transcriber()
            // English only, as it reads with Bark 3.0 Clean.
            let shape = { Tidy.dictation($0, words: Settings.words(), snippets: Settings.snippets, british: Settings.british, languages: .english) }
            func heard(until: Double, silence: Double = 0) async throws -> [HeardWord] {
                let part = Array(samples[0..<min(samples.count, Int(until * 16_000))])
                    + [Float](repeating: 0, count: Int(silence * 16_000))
                return try await transcriber.words(part, sampleRate: 16_000, model: .tidy)
            }
            _ = try await transcriber.words(Array(samples.prefix(16_000)), sampleRate: 16_000, model: .tidy)  // warm up
            var live = LiveTranscript()
            var onScreen = ""
            var deleted = 0
            func show(_ target: String) {
                deleted += LiveEdit.from(onScreen, to: target).delete
                onScreen = target
            }
            let length = Double(samples.count) / 16_000
            var now = 1.0
            while now < length {
                let started = Date.now
                let words = try await heard(until: now)
                live.heard(words, now: now)
                let took = Int(Date.now.timeIntervalSince(started) * 1000)
                show(shape(live.text).text)
                print(String(format: "%5.1f s (read %d ms): ", now, took) + onScreen)
                now += 1
            }
            live.finished(try await heard(until: length, silence: LiveTranscript.endSilence))
            show(shape(live.text).text)
            print("Corrected: \(deleted) characters deleted and typed again")
            print("Finished: " + onScreen)
            let whole = try await transcriber.transcribe(samples, sampleRate: 16_000, model: .tidy)
            print("All at once: " + shape(whole).text)
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
    dispatchMain()
}

// AI tidy-up test mode (SPEC.md 4.11): each line of a file, or one text, as if the
// speech model had just written it, through what the app does with the menu's settings
// (no tone or email layout, which depend on the app in front), with timings.
//   Vesper --tidy "so i was thinking we could go to the park what do you think"
//   Vesper --tidy-file dictations.txt [--replies] [--language en,fr]
// With --language, each part is tidied in its own language, as the app does (SPEC.md 4.14).
// A line "text before the cursor || dictation" tries it mid-sentence (SPEC.md 4.12). With --replies,
// what Apple's model wrote is shown when the final check didn't use it as it was.
if let index = CommandLine.arguments.firstIndex(where: { $0 == "--tidy" || $0 == "--tidy-file" }), index + 1 < CommandLine.arguments.count {
    let arguments = CommandLine.arguments
    Task { @MainActor in
        Settings.registerDefaults()
        let words = Settings.words(), snippets = Settings.snippets, british = Settings.british
        let triggers = snippets.map(\.trigger)
        let protected = AITidy.protected(snippets: snippets, words: words, british: british)
        let fixOn = Settings.fixCorrections
        let showReplies = arguments.contains("--replies")
        let languages = arguments.contains("--language") ? Settings.languages : .english
        let lines = arguments[index] == "--tidy" ? [arguments[index + 1]]
            : ((try? String(contentsOfFile: arguments[index + 1], encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        for whole in lines where !whole.trimmingCharacters(in: .whitespaces).isEmpty {
            let parts = whole.components(separatedBy: " || ")
            let before = parts.count == 2 ? parts[0] : nil
            let line = parts.last ?? whole
            // As in the app: the model is woken when listening starts, a second or more before.
            OnDeviceAI.warmUpTidy(british: british, language: languages.list.first(where: \.isTidiedByAI) ?? .english)
            try? await Task.sleep(for: .seconds(1))
            let started = Date.now
            let note = Note()
            let dictation = await Tidy.dictation(
                line, words: words, snippets: snippets, british: british, languages: languages, before: before,
                edit: { _ in nil },
                fix: { text, language in fixOn ? try? await OnDeviceAI.fixSelfCorrection(in: text, keeping: triggers, language: language) : nil },
                tidy: { text, language, first in
                    do {
                        guard let (reply, review) = try await OnDeviceAI.tidyReviewed(
                            text, keeping: protected, british: british, before: first ? before : nil, language: language) else {
                            await note.add("\(language.id) not asked")
                            return nil
                        }
                        // With --replies, the model's own words when they weren't used as they were.
                        let shown = showReplies && (review.refusal != nil || review.wordsPutBack > 0)
                        await note.add((languages.list.count > 1 ? "\(language.id) " : "") + review.note(for: text) + (shown ? "; the AI wrote: \(reply)" : ""))
                        return review.text.flatMap { $0 == text ? nil : $0 }
                    } catch {
                        await note.add(OnDeviceAI.message(for: error))
                        return nil
                    }
                })
            print(String(format: "IN  %@\nOUT %@\n    (%@, %.1f s)\n", whole, Tidy.spaceInFront(of: dictation.text, after: before) + dictation.text, await note.text, Date.now.timeIntervalSince(started)))
        }
        exit(0)
    }
    dispatchMain()
}

// Test mode for downloading a speech model as the iPhone does (SPEC.md 9.1): only the files, then
// loaded from them. Into a folder of its own, so the Mac's copy isn't touched.
//   Vesper --fetch folder [--exact | --ultra] [recording.wav]
if let index = CommandLine.arguments.firstIndex(of: "--fetch"), index + 1 < CommandLine.arguments.count {
    let folder = URL(fileURLWithPath: CommandLine.arguments[index + 1], isDirectory: true)
    let model = CommandLine.arguments.contains("--exact") ? SpeechModel.exact : CommandLine.arguments.contains("--ultra") ? .ultra : .tidy
    let recording = CommandLine.arguments.first { $0.hasSuffix(".wav") }
    Task {
        do {
            let began = Date.now
            try await model.fetch(into: folder)
            print(String(format: "Downloaded in %.0f s: %@", Date.now.timeIntervalSince(began), model.isCopied(to: folder) ? "all there" : "NOT all there"))
            let transcriber = Transcriber(folder: folder)
            let loading = Date.now
            try await transcriber.prepare(model)
            print(String(format: "Loaded in %.1f s", Date.now.timeIntervalSince(loading)))
            if let recording {
                let samples = try Transcriber.samples(fromFile: URL(fileURLWithPath: recording))
                print("Heard: " + (try await transcriber.transcribe(samples, sampleRate: 16_000, model: model)))
            }
            exit(0)
        } catch {
            print("Failed: \(error.localizedDescription)")
            exit(1)
        }
    }
    dispatchMain()
}

// Test mode for a dictation finished before the speech model is ready (SPEC.md 9.1): starts both
// copies loading as the iPhone does, asks for the text straight away, and says which wrote it and when.
//   Vesper --straight-away recording.wav [--exact | --ultra]
if let index = CommandLine.arguments.firstIndex(of: "--straight-away"), index + 1 < CommandLine.arguments.count {
    let file = URL(fileURLWithPath: CommandLine.arguments[index + 1])
    let model = CommandLine.arguments.contains("--exact") ? SpeechModel.exact : CommandLine.arguments.contains("--ultra") ? .ultra : .tidy
    Task {
        do {
            let samples = try Transcriber.samples(fromFile: file)
            let transcriber = Transcriber(standInFirst: true)
            let began = Date.now
            let ready = Task {
                try await transcriber.prepare(model)
                return Date.now.timeIntervalSince(began)
            }
            Task {
                let came = switch await transcriber.prepareStandIn(model) {
                case .ready: "ready"
                case .notNeeded: "not needed"
                case .failed(let why): "failed (\(why))"
                }
                print(String(format: "The main processor's copy: %@ after %.1f s", came, Date.now.timeIntervalSince(began)))
            }
            let text = try await transcriber.transcribe(samples, sampleRate: 16_000, model: model)
            let took = Date.now.timeIntervalSince(began)
            print("Heard: " + text)
            print(String(format: "Written after %.1f s, on the %@", took, await transcriber.usedStandIn ? "main processor" : "Neural Engine"))
            print(String(format: "The Neural Engine's copy was ready after %.1f s", try await ready.value))
            let again = try await transcriber.transcribe(samples, sampleRate: 16_000, model: model)
            print("Then on the \(await transcriber.usedStandIn ? "main processor" : "Neural Engine"): \(again == text ? "the same text" : again)")
            exit(0)
        } catch {
            print("Failed: \(error.localizedDescription)")
            exit(1)
        }
    }
    dispatchMain()
}

// Test mode for a faster finish (SPEC.md 4.11): plays a recording at the speed it was made, reading and
// tidying along as the iPhone does, then says how long the end took beside doing it all at the end.
//   Vesper --ahead recording.wav [--exact | --ultra] [--language fr]
if let index = CommandLine.arguments.firstIndex(of: "--ahead"), index + 1 < CommandLine.arguments.count {
    let file = URL(fileURLWithPath: CommandLine.arguments[index + 1])
    let languages = Settings.languages
    if !languages.typesAsYouSpeak {
        // Hebrew's model writes once you stop and Apple's model isn't asked, so nothing reads ahead (SPEC.md 4.14).
        FileHandle.standardError.write(Data("Hebrew doesn't read ahead. Try --transcribe file.wav --language he instead.\n".utf8))
        exit(1)
    }
    let model = (CommandLine.arguments.contains("--exact") ? SpeechModel.exact : CommandLine.arguments.contains("--ultra") ? .ultra : .tidy).used(for: languages)
    // Read ahead in the one language Apple's model is asked about; with more, each part is asked at the end.
    let ahead = languages.only.flatMap { $0.isTidiedByAI ? $0 : nil }
    Task { @MainActor in
        Settings.registerDefaults()
        let words = Settings.words(), snippets = Settings.snippets, british = Settings.british
        let triggers = snippets.map(\.trigger), protected = AITidy.protected(snippets: snippets, words: words, british: british)
        do {
            let samples = try Transcriber.samples(fromFile: file)
            let transcriber = Transcriber()
            try await transcriber.prepare(model)
            @MainActor func reader() -> ReadAhead {
                ReadAhead(
                    fix: ahead != nil, tidy: ahead != nil, british: british, before: nil, triggers: triggers, protected: protected,
                    language: ahead ?? .english,
                    write: { raw, fix, tidy in
                        await Tidy.dictation(
                            model.withoutFillers(raw, among: languages), words: words, snippets: snippets, british: british, languages: languages,
                            edit: { _ in nil },
                            fix: { text, language in
                                ahead != nil ? await fix(text) : try? await OnDeviceAI.fixSelfCorrection(in: text, keeping: triggers, language: language)
                            },
                            tidy: { text, language, _ in
                                ahead != nil ? await tidy(text) : try? await OnDeviceAI.tidy(text, keeping: protected, british: british, language: language)
                            })
                    })
            }
            for along in [true, false] {
                OnDeviceAI.warmUpTidy(british: british, language: languages.list.first(where: \.isTidiedByAI) ?? .english)
                let reader = reader()
                let began = ContinuousClock.now
                if along {
                    reader.start(
                        sampleRate: 16_000,
                        heard: { from in
                            let now = min(samples.count, Int((ContinuousClock.now - began) / .seconds(1) * 16_000))
                            return from < now ? Array(samples[from..<now]) : []
                        },
                        read: { try? await transcriber.transcribe($0, sampleRate: 16_000, model: model) })
                }
                try await Task.sleep(for: .seconds(along ? Double(samples.count) / 16_000 : 2))
                let stopped = ContinuousClock.now
                reader.stop()
                await reader.lastReading()
                let raw = try await transcriber.transcribe(samples, sampleRate: 16_000, model: model)
                let read = (ContinuousClock.now - stopped) / .seconds(1)
                let (dictation, report) = await reader.finish(raw)
                print(String(format: "%@: %.2f seconds to read, %.2f in all", along ? "Reading along" : "All at the end", read, (ContinuousClock.now - stopped) / .seconds(1)))
                print("  \(report.pieces) pieces, \(report.early) done early, \(report.changed) changed, \(report.late) not done\(report.fixed ? ", a self-correction fixed" : "")\(report.problem.map { ", problem: \($0)" } ?? "")")
                print("  \(dictation.text)")
            }
            exit(0)
        } catch {
            print("Couldn't: \(error.localizedDescription)")
            exit(1)
        }
    }
    dispatchMain()
}

/// What happened to one line in --tidy, for printing.
actor Note {
    private var notes: [String] = []
    var text: String { notes.isEmpty ? "too short or long to ask" : notes.joined(separator: "; ") }
    func set(_ value: String) { notes = [value] }
    /// One for each part of a dictation in more than one language.
    func add(_ value: String) { notes.append(value) }
}

// Test mode for spoken edits (SPEC.md 4.13): what Vesper would ask about each line of a file,
// or one dictation, and the text if the answer is yes.
//   Vesper --edit "Hi Sam, are you free on Monday? No, start again. Hi Sam, lunch on Friday?"
//   Vesper --edit-file dictations.txt
if let index = CommandLine.arguments.firstIndex(where: { $0 == "--edit" || $0 == "--edit-file" }), index + 1 < CommandLine.arguments.count {
    let arguments = CommandLine.arguments
    Task {
        let lines = arguments[index] == "--edit" ? [arguments[index + 1]]
            : ((try? String(contentsOfFile: arguments[index + 1], encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        OnDeviceAI.warmUpTidy(british: true)
        try? await Task.sleep(for: .seconds(1))
        for line in lines {
            let started = Date.now
            var found = "NONE"
            do {
                if let proposal = try await OnDeviceAI.spokenEdit(in: line) {
                    found = "ASK  \(proposal.question)\nYES  \(proposal.text)"
                } else if !SpokenEdit.worthAsking(line) {
                    found = "NONE (the AI wasn't asked)"
                }
            } catch {
                found = OnDeviceAI.message(for: error)
            }
            print(String(format: "IN   %@\n%@\n     (%.1f s)\n", line, found, Date.now.timeIntervalSince(started)))
        }
        exit(0)
    }
    dispatchMain()
}

// Test modes for the on-device AI, run the same way as in the app:
//   Vesper --rewrite "make this friendlier" "Send me the report."   (Command Mode)
//   Vesper --fix "Monday, no wait, I mean Tuesday."                 (self-corrections)
if let index = CommandLine.arguments.firstIndex(where: { $0 == "--rewrite" || $0 == "--fix" }), index + 1 < CommandLine.arguments.count {
    let arguments = CommandLine.arguments
    Task { @MainActor in
        Settings.registerDefaults()
        let words = Settings.words()
        do {
            if arguments[index] == "--rewrite" {
                let selection = index + 2 < arguments.count ? arguments[index + 2] : nil
                let reply = try await OnDeviceAI.respond(
                    instructions: CommandMode.instructions(british: Settings.british),
                    prompt: CommandMode.prompt(instruction: arguments[index + 1], selection: selection), within: 20)
                print(CommandMode.finish(reply: reply, words: words, british: Settings.british, replacingSelection: selection != nil))
            } else {
                // Emoji as pictures, as the app shows the fix them (OnDeviceAI.fixSelfCorrection).
                let said = SelfCorrection.shown(arguments[index + 1])
                let reply = try await OnDeviceAI.respond(
                    instructions: SelfCorrection.instructions, prompt: SelfCorrection.prompt(said), within: 3)
                print(SelfCorrection.accept(original: said, fixed: reply, keeping: Settings.snippets.map(\.trigger)) ?? said)
            }
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("\(OnDeviceAI.message(for: error))\n".utf8))
            exit(1)
        }
    }
    dispatchMain()
}

// Pictures of the set-up window (SPEC.md 7.5) in each state, for checking its layout:
//   Vesper --set-up-pictures folder
if let index = CommandLine.arguments.firstIndex(of: "--set-up-pictures"), index + 1 < CommandLine.arguments.count {
    let folder = URL(fileURLWithPath: CommandLine.arguments[index + 1])
    _ = NSApplication.shared
    do {
        try SetUpWindow.pictures(in: folder)
        print("Saved in \(folder.path)")
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
        exit(1)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
