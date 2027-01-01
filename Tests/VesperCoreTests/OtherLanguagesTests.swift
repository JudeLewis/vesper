import Foundation
import Testing
@testable import VesperCore

@Suite("4.14 Other languages")
struct OtherLanguagesTests {
    let french = DictationLanguage(saved: "fr")
    let german = DictationLanguage(saved: "de")
    let spanish = DictationLanguage(saved: "es")

    @Test func theChoiceIsSavedByItsCode() {
        #expect(DictationLanguage(saved: nil) == .english)
        #expect(DictationLanguage(saved: "fr").inEnglish == "French")
        #expect(DictationLanguage(saved: "uk").inEnglish == "Ukrainian")
        // One no longer offered goes back to English.
        #expect(DictationLanguage(saved: "xx") == .english)
    }

    @Test func everyLanguageUltraHearsAndHebrew() {
        #expect(DictationLanguage.others.count == 25)
        #expect(Set(DictationLanguage.all.map(\.id)).count == 26)
        #expect(!DictationLanguage.others.contains { $0.isEnglish })
        // In the order of their names in English, as most people looking for one will know it.
        #expect(DictationLanguage.others.map(\.inEnglish) == DictationLanguage.others.map(\.inEnglish).sorted())
    }

    @Test func onlyEnglishCanUseBark() {
        #expect(!DictationLanguage.english.needsUltra)
        #expect(DictationLanguage.others.filter { !$0.isHebrew }.allSatisfy { $0.needsUltra })
    }

    @Test func hebrewHasItsOwnModel() {
        let hebrew = DictationLanguage(saved: "he")
        #expect(hebrew.inEnglish == "Hebrew" && hebrew.name == "עברית")
        #expect(hebrew.isHebrew && !hebrew.needsUltra && !hebrew.isEnglish)
        // It writes once you stop.
        #expect(!hebrew.typesAsYouSpeak)
        #expect(DictationLanguage.all.filter(\.isHebrew).count == 1)
        #expect(french.typesAsYouSpeak && DictationLanguage.english.typesAsYouSpeak)
        #expect(Tidy.dictation("  שלום,   מה שלומך? ", words: [], british: true, language: hebrew).text == "שלום, מה שלומך?")
    }

    @Test func theHebrewModelIsTheVersionTried() throws {
        // About 900 MB, from one fixed version, every file with its fingerprint.
        #expect(HebrewModel.size == 900_132_041)
        #expect(HebrewModel.revision.count == 40)
        #expect(HebrewModel.files.allSatisfy { $0.fingerprint.count == 64 && $0.size > 0 })
        #expect(Set(HebrewModel.files.map(\.path)).count == HebrewModel.files.count)
        let encoder = try #require(HebrewModel.files.first { $0.path == "AudioEncoder.mlmodelc/weights/weight.bin" })
        #expect(HebrewModel.address(of: encoder).absoluteString
            == "https://huggingface.co/eranshir/ivrit-ai-whisper-large-v3-turbo-coreml-int8/resolve/569118ac51ac2d85cb90f88e6f798058f74b3fa4/AudioEncoder.mlmodelc/weights/weight.bin")
    }

    @Test func aStoppedDownloadCarriesOn() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "hebrew-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(HebrewModel.missing(in: folder).count == HebrewModel.files.count)
        #expect(HebrewModel.downloaded(in: folder) == 0)
        // One file whole, and part of another.
        let whole = HebrewModel.files.first { $0.path == "config.json" }!
        let part = HebrewModel.files.first { $0.path == "vocab.json" }!
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(count: Int(whole.size)).write(to: folder.appending(path: whole.path))
        try Data(count: 1000).write(to: HebrewModel.partial(part, in: folder))
        #expect(!HebrewModel.missing(in: folder).contains(whole))
        #expect(HebrewModel.missing(in: folder).contains(part))
        #expect(HebrewModel.downloaded(in: folder) == whole.size + 1000)
        // The wrong size is fetched again.
        try Data(count: 10).write(to: folder.appending(path: whole.path))
        #expect(HebrewModel.missing(in: folder).contains(whole))
    }

    @Test func theDownloadAsksForPiecesAndChecksTheAnswers() {
        let file = HebrewModel.File(path: "model.bin", size: 40_000_000, fingerprint: "")
        let piece = HebrewModel.piece
        #expect(HebrewModel.range(from: 0, of: file) == "bytes=0-\(piece - 1)")
        #expect(HebrewModel.range(from: piece, of: file) == "bytes=\(piece)-\(2 * piece - 1)")
        // The last piece stops at the end.
        #expect(HebrewModel.range(from: 2 * piece, of: file) == "bytes=\(2 * piece)-39999999")
        // Carrying on, unless the partial file has grown too big.
        #expect(HebrewModel.carryOn(from: 1000, of: file) == 1000)
        #expect(HebrewModel.carryOn(from: file.size, of: file) == file.size)
        #expect(HebrewModel.carryOn(from: file.size + 1, of: file) == 0)
        // A piece, or the whole file from the start; nothing else.
        #expect(HebrewModel.accepts(status: 206, bytes: Int(piece), from: piece, of: file))
        #expect(!HebrewModel.accepts(status: 206, bytes: 0, from: piece, of: file))
        #expect(!HebrewModel.accepts(status: 206, bytes: Int(file.size), from: piece, of: file))
        #expect(HebrewModel.accepts(status: 200, bytes: Int(file.size), from: 0, of: file))
        #expect(!HebrewModel.accepts(status: 200, bytes: Int(file.size), from: 1000, of: file))
        #expect(!HebrewModel.accepts(status: 200, bytes: Int(piece), from: 0, of: file))
        #expect(!HebrewModel.accepts(status: 404, bytes: 100, from: 0, of: file))
        #expect(!HebrewModel.accepts(status: 416, bytes: 100, from: 0, of: file))
    }

    @Test func fingerprintsAreSHA256() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "fingerprint-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("abc".utf8).write(to: file)
        #expect(try HebrewModel.fingerprint(of: file) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    @Test func theCardSaysHowBigTheDownloadIs() {
        #expect(ReadyWait.why(.download, retrying: false).contains("600 MB"))
        #expect(ReadyWait.why(.download, retrying: false, megabytes: 900).contains("900 MB"))
    }

    @Test func englishIsNamedWithUKOrUS() {
        #expect(DictationLanguage.english.title(british: true) == "English (UK)")
        #expect(DictationLanguage.english.title(british: false) == "English (US)")
        #expect(french.title(british: true) == "Français")
    }

    @Test func settingsListsEnglishTwiceThenTheOthers() {
        #expect(DictationLanguage.choice(.english, british: true) == "en-GB")
        #expect(DictationLanguage.choice(.english, british: false) == "en-US")
        #expect(DictationLanguage.choice(french, british: true) == "fr")
        // UK or US comes with English; another language leaves it as it was.
        #expect(DictationLanguage.chosen("en-GB") == (.english, true))
        #expect(DictationLanguage.chosen("en-US") == (.english, false))
        #expect(DictationLanguage.chosen("fr") == (french, nil))
        for language in DictationLanguage.all {
            for british in [true, false] {
                let back = DictationLanguage.chosen(DictationLanguage.choice(language, british: british))
                #expect(back.language == language)
                #expect(back.british == (language.isEnglish ? british : nil))
            }
        }
    }

    @Test func feedbackSaysTheLanguage() {
        let lines = { (languages: SpokenLanguages) in
            Feedback.details(
                app: "0.4", system: "macOS", version: "27.2", model: "Mac16,10", ai: .on, speech: "Ultra (ultra)", aiTidy: false,
                british: true, languages: languages
            ).map { "\($0.0): \($0.1)" }
        }
        #expect(!lines(.english).contains { $0.hasPrefix("Language") })
        #expect(lines(SpokenLanguages([german])).last == "Languages: German")
        #expect(lines(SpokenLanguages([german, .english])).last == "Languages: English, German")
    }

    @Test func theEnglishRulesWouldHarmThese() {
        // Why the rules are off: "color" is Spanish too, and "er" is German for "he".
        #expect(Tidy.dictation("El color favorito de Ana es el gris.", words: [], british: true).text == "El colour favorito de Ana es el gris.")
        #expect(Tidy.withoutFillers("Er sagt, er kommt morgen.", in: .english) == "Sagt, kommt morgen.")
    }

    @Test func theTextIsLeftAsTheModelWroteIt() {
        for (language, said) in [
            (spanish, "El color favorito de Ana es el gris."),
            (german, "Er sagt, er kommt morgen."),
            (french, "Il est neuf heures. Um, je pense que oui."),
        ] {
            let raw = Tidy.withoutFillers(said, in: language)
            #expect(Tidy.dictation(raw, words: [], british: true, language: language).text == said)
            #expect(Tidy.dictation(raw, words: [], british: false, language: language, email: true, style: .veryCasual).text == said)
            #expect(Tidy.dictation(finished: raw, words: [], british: true, language: language).text == said)
        }
    }

    @Test func spacesAndACapitalToStart() {
        let russian = DictationLanguage(saved: "ru")
        #expect(Tidy.dictation("  привет,   как дела? ", words: [], british: true, language: russian).text == "Привет, как дела?")
        // Silence that came back as a lone full stop.
        #expect(Tidy.dictation(" . ", words: [], british: true, language: french).text == "")
    }

    @Test func theDictionaryAndSnippetsStillWork() {
        let words = [WordEntry(heard: "vesper", written: "Vesper"), WordEntry(heard: "chez nous", written: "Chez Nous")]
        let snippets = [Snippet(trigger: "mon adresse", text: "12 rue de la Paix, Paris")]
        #expect(
            Tidy.dictation("J'utilise vesper chez nous.", words: words, british: true, language: french).text
                == "J'utilise Vesper Chez Nous.")
        #expect(
            Tidy.dictation("Voici mon adresse.", words: words, snippets: snippets, british: true, language: french).text
                == "Voici 12 rue de la Paix, Paris.")
    }

    @Test func appleIntelligenceIsNeverAsked() async {
        let asked = Asked()
        let dictation = await Tidy.dictation(
            "Er sagt, er kommt morgen.", words: [], british: true, language: german,
            fix: { _ in await asked.note(); return "Er kommt." },
            tidy: { _ in await asked.note(); return "Er kommt." })
        #expect(dictation.text == "Er sagt, er kommt morgen.")
        #expect(await asked.times == 0)
    }

    @Test func englishStillAsksIt() async {
        let asked = Asked()
        _ = await Tidy.dictation(
            "Let's meet on Monday.", words: [], british: true, language: .english,
            fix: { _ in await asked.note(); return nil },
            tidy: { _ in await asked.note(); return nil })
        #expect(await asked.times == 2)
    }
}

private actor Asked {
    var times = 0
    func note() { times += 1 }
}

@Suite("4.14 Other languages: Hebrew's model beside the main one on the iPhone")
struct HebrewBesideTests {
    @Test func memoryWarningsDontStartItOverAndOver() {
        var beside = HebrewBeside()
        #expect(beside.shouldPrepare(downloaded: true, wanted: true))
        beside.letGo()
        #expect(!beside.shouldPrepare(downloaded: true, wanted: false), "not after a dictation with no Hebrew in it")
        #expect(beside.shouldPrepare(downloaded: true, wanted: true))
        beside.letGo()
        #expect(!beside.shouldPrepare(downloaded: true, wanted: true), "not until Vesper is next opened")
    }

    @Test func aStoppedDownloadAlwaysCarriesOn() {
        var beside = HebrewBeside()
        for _ in 0..<5 { beside.letGo() }
        #expect(beside.shouldPrepare(downloaded: false, wanted: false))
    }

    @Test func whatIsDownloadingIsNamed() {
        #expect(HomePage.hebrewLine(percent: 40) == "Downloading the Hebrew model: 40%. You can talk meanwhile.")
        #expect(AppGettingReady.title(.downloading(percent: 1, retrying: false), hebrew: true) == "Downloading the Hebrew model")
        #expect(AppGettingReady.title(.gettingReady, hebrew: true) == "Tuning in")
    }
}
