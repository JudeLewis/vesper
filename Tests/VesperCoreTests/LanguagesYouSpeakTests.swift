import Foundation
import Testing
@testable import VesperCore

@Suite("4.14 Other languages: the languages you speak")
struct LanguagesYouSpeakTests {
    let french = DictationLanguage(code: "fr")!
    let german = DictationLanguage(code: "de")!
    let spanish = DictationLanguage(code: "es")!
    let polish = DictationLanguage(code: "pl")!
    var englishFrench: SpokenLanguages { SpokenLanguages([.english, french]) }

    // MARK: The setting

    @Test func savedAsCodesAndNeverEmpty() {
        #expect(SpokenLanguages(saved: nil) == .english)
        #expect(SpokenLanguages(saved: "") == .english)
        #expect(SpokenLanguages(saved: "he,en,fr").saved == "en,fr,he")
        // Codes no longer offered are left out.
        #expect(SpokenLanguages(saved: "xx,fr").list == [french])
        #expect(SpokenLanguages(saved: "xx") == .english)
        // The last one can't be unticked.
        #expect(SpokenLanguages.english.with(.english, on: false) == .english)
        #expect(englishFrench.with(.english, on: false).list == [french])
        #expect(SpokenLanguages.english.with(.hebrew, on: true).list == [.english, .hebrew])
    }

    @Test func tappingALanguageTicksOrUnticksIt() {
        let uk = DictationLanguage.choice(.english, british: true), us = DictationLanguage.choice(.english, british: false)
        // Another language is added, then taken away again.
        #expect(SpokenLanguages.english.choosing("fr", british: true) == (englishFrench, true))
        #expect(englishFrench.choosing("fr", british: false) == (.english, false))
        // The other English only switches UK and US, and keeps English ticked.
        #expect(englishFrench.choosing(us, british: true) == (englishFrench, false))
        // The same English again unticks it, unless it's the last one.
        #expect(englishFrench.choosing(uk, british: true) == (SpokenLanguages([french]), true))
        #expect(SpokenLanguages.english.choosing(uk, british: true) == (.english, true))
        // English ticked again from another language alone, as the one tapped.
        #expect(SpokenLanguages([french]).choosing(us, british: true) == (englishFrench, false))
    }

    @Test func whichModelHearsThem() {
        #expect(!SpokenLanguages.english.needsUltra)
        #expect(englishFrench.needsUltra)
        #expect(SpokenLanguages([french]).needsUltra)
        // Hebrew alone uses its own model; Hebrew with others, Ultra first.
        let hebrew = SpokenLanguages([.hebrew])
        #expect(hebrew.hebrewOnly && !hebrew.needsUltra && !hebrew.hebrewToo && !hebrew.typesAsYouSpeak)
        let englishHebrew = SpokenLanguages([.english, .hebrew])
        #expect(englishHebrew.needsUltra && englishHebrew.hebrewToo && !englishHebrew.hebrewOnly && englishHebrew.typesAsYouSpeak)
    }

    @Test func appleIntelligenceKnowsEightMore() {
        #expect(DictationLanguage.all.filter(\.isTidiedByAI).map(\.id).sorted() == ["da", "de", "en", "es", "fr", "it", "nl", "pt", "sv"])
        #expect(!DictationLanguage.hebrew.isTidiedByAI && !polish.isTidiedByAI)
        #expect(SpokenLanguages([.hebrew, polish]).anyTidiedByAI == false)
        #expect(SpokenLanguages([.hebrew, french]).anyTidiedByAI)
        // Each has its words, examples and email phrases.
        for language in DictationLanguage.all where language.isTidiedByAI && !language.isEnglish {
            let words = try! #require(LanguageWords.of(language))
            #expect(words.tidyExamples.count >= 4 && words.fixExamples.count >= 3, "\(language.id)")
            #expect(!words.negations.isEmpty && !words.cues.isEmpty && !words.greetings.isEmpty && !words.signOffs.isEmpty, "\(language.id)")
        }
    }

    @Test func settingsSaysThemAll() {
        #expect(SpokenLanguages.english.title(british: true) == "English (UK)")
        #expect(SpokenLanguages([.english, french, .hebrew]).title(british: false) == "English (US), Français, עברית")
    }

    // MARK: Which language each sentence is in

    @Test func eachSentenceFindsItsLanguage() {
        let parts = LanguageMix.parts(
            of: "I'll be home late tonight, so start dinner without me. Je serai en retard ce soir, commence le dîner sans moi. Also, can you pick up some milk on the way?",
            among: englishFrench)
        #expect(parts.map(\.language) == [.english, french, .english])
        #expect(parts[1].text == "Je serai en retard ce soir, commence le dîner sans moi.")
        #expect(LanguageMix.main(of: parts) == .english)
    }

    @Test func shortSentencesGoWithTheirNeighbours() {
        // "Merci." alone is too short to tell, so it goes with the French before it.
        let parts = LanguageMix.parts(of: "On se voit demain au restaurant vers huit heures. Merci. See you there, my friend.", among: englishFrench)
        #expect(parts.map(\.language) == [french, .english])
        #expect(parts[0].text.hasSuffix("Merci."))
        // A dictation too short to tell takes the last dictation's language.
        #expect(LanguageMix.parts(of: "Super!", among: englishFrench, last: french).map(\.language) == [french])
        #expect(LanguageMix.parts(of: "Super!", among: englishFrench).map(\.language) == [.english])
    }

    @Test func oneLanguageIsOnePart() {
        #expect(LanguageMix.parts(of: "Bonjour à tous. Hello everyone.", among: .english) == [LanguageMix.Part(.english, "Bonjour à tous. Hello everyone.")])
        #expect(LanguageMix.parts(of: "   ", among: englishFrench).isEmpty)
    }

    @Test func hebrewIsKnownByItsLetters() {
        let parts = LanguageMix.parts(of: "I'll be late. אני אחזור מאוחר הלילה. See you soon, everyone.", among: SpokenLanguages([.english, .hebrew]))
        #expect(parts.map(\.language) == [.english, .hebrew, .english])
    }

    @Test func sentencesSplitAtTheirEnds() {
        #expect(LanguageMix.sentences("It costs 3.50 today. Really? Yes!\nNew line") == ["It costs 3.50 today.", "Really?", "Yes!", "New line"])
    }

    // MARK: Hebrew among other languages

    func heard(_ words: [(String, Float)]) -> [HeardWord] {
        words.enumerated().map { index, word in HeardWord(word.0, start: Double(index), end: Double(index) + 0.8, confidence: word.1) }
    }

    @Test func sentencesUltraWasntSureOfGoToHebrew() {
        let words = heard([
            ("I'll", 0.99), ("be", 0.98), ("late.", 0.97),
            ("Anih", 0.31), ("Zhomeuharilaila,", 0.22), ("Tathilule", 0.4), ("Holbil", 0.5), ("Adai.", 0.62),
            ("See", 0.99), ("you", 0.99), ("soon.", 0.95),
        ])
        #expect(LanguageMix.unsure(words) == [3..<8])
        // Cut halfway between the neighbouring words.
        #expect(LanguageMix.span(of: 3..<8, in: words, length: 11) == 2.9...7.9)
        #expect(LanguageMix.text(of: words, replacing: [3..<8], with: ["אני אחזור מאוחר הלילה, תתחילו לאכול בלעדיי."])
            == "I'll be late. אני אחזור מאוחר הלילה, תתחילו לאכול בלעדיי. See you soon.")
        // An empty answer keeps what Ultra wrote.
        #expect(LanguageMix.text(of: words, replacing: [3..<8], with: [""]) == words.map(\.text).joined(separator: " "))
        // While you talk, those words aren't shown.
        #expect(LanguageMix.sure(words).map(\.text) == ["I'll", "be", "late.", "See", "you", "soon."])
    }

    @Test func aSureSentenceWithOneUnsureWordStays() {
        let words = heard([("Send", 0.99), ("it", 0.98), ("to", 0.99), ("Siobhan", 0.45), ("tomorrow", 0.97), ("please.", 0.99)])
        #expect(LanguageMix.unsure(words).isEmpty)
        // Unsure sentences next to each other go together; a last one with no full stop counts too.
        let two = heard([("Shlom", 0.3), ("Sophie.", 0.5), ("Ania", 0.4), ("harairav", 0.3)])
        #expect(LanguageMix.unsure(two) == [0..<4])
        #expect(LanguageMix.span(of: 0..<4, in: two, length: 5) == 0...5)
    }

    /// A made-up recording at 1,000 samples a second: a voice (a steady tone) where `voiced` says, silence elsewhere.
    func recording(seconds: Double, voiced: [ClosedRange<Double>], loudness: Float = 0.2) -> [Float] {
        (0..<Int(seconds * 1000)).map { sample in
            let time = Double(sample) / 1000
            return voiced.contains { $0 ~= time } ? loudness * (sample % 2 == 0 ? 1 : -1) : 0
        }
    }

    @Test func speechUltraWroteNothingForGoesToHebrew() {
        // An English sentence, then three seconds of Hebrew Ultra wrote nothing for (it does,
        // said soon after English), then English again.
        let words = [
            HeardWord("I'll", start: 0, end: 0.3, confidence: 0.99), HeardWord("be", start: 0.3, end: 0.5, confidence: 0.99),
            HeardWord("late.", start: 0.5, end: 1, confidence: 0.98),
            HeardWord("See", start: 5, end: 5.3, confidence: 0.99), HeardWord("you.", start: 5.3, end: 5.8, confidence: 0.99),
        ]
        let samples = recording(seconds: 6, voiced: [0...1, 1.5...4.5, 5...5.8])
        let all = LanguageMix.withUnheard(words, in: samples, sampleRate: 1000)
        #expect(all.map(\.text) == ["I'll", "be", "late.", "", "See", "you."])
        #expect(abs(all[3].start - 1.35) < 0.05 && abs(all[3].end - 4.65) < 0.05)
        #expect(LanguageMix.unsure(all) == [3..<4])
        // Hebrew's model is taken there, with the full stop it left off.
        #expect(LanguageMix.text(of: all, replacing: [3..<4], with: ["אני אחזור מאוחר"]) == "I'll be late. אני אחזור מאוחר. See you.")
        // Anything else there was most likely another voice: left out.
        #expect(LanguageMix.text(of: all, replacing: [3..<4], with: ["Thanks for watching."]) == "I'll be late. See you.")
        #expect(LanguageMix.text(of: all, replacing: [3..<4], with: [""]) == "I'll be late. See you.")
    }

    @Test func pausesBreathsAndQuieterSoundsAreNotSpeech() {
        let words = [HeardWord("Hello.", start: 0, end: 1, confidence: 0.99), HeardWord("Bye.", start: 4, end: 5, confidence: 0.99)]
        // A pause, a short sound, and a long one much quieter than the words.
        for between in [[], [2...2.4], [1.5...3.5]] {
            let loud = recording(seconds: 5, voiced: [0...1, 4...5])
            let quiet = recording(seconds: 5, voiced: between, loudness: 0.02)
            let short = recording(seconds: 5, voiced: between.filter { $0.upperBound - $0.lowerBound < 0.5 })
            for extra in [quiet, short] {
                let samples = zip(loud, extra).map { $0 + $1 }
                #expect(LanguageMix.withUnheard(words, in: samples, sampleRate: 1000) == words)
            }
        }
        // Nothing written at all: the whole recording, if there's speech in it.
        #expect(LanguageMix.withUnheard([], in: recording(seconds: 3, voiced: [0.5...2.5]), sampleRate: 1000).map(\.text) == [""])
        #expect(LanguageMix.withUnheard([], in: recording(seconds: 3, voiced: []), sampleRate: 1000).isEmpty)
    }

    @Test func unheardSpeechBesideAnUnsureSentenceGoesWithIt() {
        let words = [
            HeardWord("Okay.", start: 0, end: 0.5, confidence: 0.99),
            HeardWord("Shlom", start: 0.6, end: 1, confidence: 0.3), HeardWord("Sophie.", start: 1, end: 1.5, confidence: 0.4),
            HeardWord("", start: 2, end: 3.5, confidence: 0),
        ]
        #expect(LanguageMix.unsure(words) == [1..<4])
    }

    // MARK: Each part in its own way

    @Test func englishPartsGetTheEnglishStepsAndTheOthersDont() {
        // "Um" goes before the text steps, as the speech model's text comes in (`withoutFillers`).
        let raw = Tidy.withoutFillers(
            "My favorite color is blue, um, really. Ma couleur préférée est le bleu, euh, vraiment. Twenty people came.", among: englishFrench)
        let text = Tidy.dictation(raw, words: [], british: true, languages: englishFrench).text
        #expect(text == "My favourite colour is blue, really. Ma couleur préférée est le bleu, vraiment. 20 people came.")
    }

    @Test func spokenCommandsWorkAnywhere() {
        let dictation = Tidy.dictation(
            "On se retrouve au café demain matin vers dix heures. New paragraph. See you there, Sam. Press enter.",
            words: [], british: true, languages: englishFrench)
        #expect(dictation.text == "On se retrouve au café demain matin vers dix heures.\n\nSee you there, Sam.")
        #expect(dictation.pressEnter)
    }

    @Test func anotherLanguageAloneGetsItsSoundsTakenOut() {
        let text = Tidy.dictation("Euh, je pense qu'on pourrait aller au parc.", words: [], british: true, languages: SpokenLanguages([french])).text
        #expect(text == "Je pense qu'on pourrait aller au parc.")
        // A German start never loses its capital mid-sentence, as every noun has one.
        let german = Tidy.dictation("Kaffee ist fertig.", words: [], british: true, languages: SpokenLanguages([german]), before: "Ich glaube, der").text
        #expect(german == "Kaffee ist fertig.")
    }

    @Test func emailsInOtherLanguages() {
        let laidOut = Tidy.dictation(
            "Bonjour Sophie. Merci pour le rapport, il est parfait. Cordialement, Jude.",
            words: [], british: true, languages: SpokenLanguages([french]), email: true).text
        #expect(laidOut == "Bonjour Sophie,\n\nMerci pour le rapport, il est parfait.\n\nCordialement,\nJude")
        // Hebrew has no capitals: the name runs up to the comma.
        #expect(EmailLayout.apply("שלום דני, מה נשמע? תודה, רון.", languages: [.hebrew]) == "שלום דני,\n\nמה נשמע?\n\nתודה,\nרון")
        #expect(EmailLayout.apply("שלום מה נשמע היום", languages: [.hebrew]) == "שלום מה נשמע היום")
        // English alone is as before.
        #expect(EmailLayout.apply("Hi Sam. Thanks for the report. Best, Alex.", languages: [.english]) == EmailLayout.apply("Hi Sam. Thanks for the report. Best, Alex."))
    }

    @Test func tonesWorkInAnyLanguage() {
        let text = Tidy.dictation("C'est une super nouvelle.", words: [], british: true, languages: SpokenLanguages([french]), style: .bright).text
        #expect(text == "C'est une super nouvelle!")
    }

    @Test func eachPartIsAskedAboutInItsOwnLanguage() async {
        let asked = Asked()
        let dictation = await Tidy.dictation(
            "I'll be home late tonight, so start dinner. Je serai en retard ce soir, commence sans moi.",
            words: [], british: true, languages: englishFrench,
            edit: { whole in await asked.add("edit: \(whole)"); return nil },
            fix: { text, language in await asked.add("fix \(language.id): \(text)"); return nil },
            tidy: { text, language, first in
                await asked.add("tidy \(language.id)\(first ? " first" : "")")
                return language.isEnglish ? nil : text.replacingOccurrences(of: "commence", with: "commence le dîner")
            })
        #expect(await asked.all == [
            "edit: I'll be home late tonight, so start dinner. Je serai en retard ce soir, commence sans moi.",
            "fix en: I'll be home late tonight, so start dinner.", "tidy en first",
            "fix fr: Je serai en retard ce soir, commence sans moi.", "tidy fr",
        ])
        #expect(dictation.text == "I'll be home late tonight, so start dinner. Je serai en retard ce soir, commence le dîner sans moi.")
    }

    @Test func aSpokenEditChangesTheWhole() async {
        let dictation = await Tidy.dictation(
            "Bonjour à tous, on commence la réunion. Delete all that.", words: [], british: true, languages: englishFrench,
            edit: { _ in "" }, fix: { _, _ in nil }, tidy: { _, _, _ in nil })
        #expect(dictation.text.isEmpty)
        // The iPhone asks about the same words `edit` is given.
        let said = "Bonjour à tous, euh, on commence. delete the last sentence"
        let asked = SpokenEdit.askedAbout(said, words: [], british: true, languages: englishFrench, last: nil)
        let given = Given()
        _ = await Tidy.dictation(said, words: [], british: true, languages: englishFrench,
                                 edit: { await given.set($0) }, fix: { _, _ in nil }, tidy: { _, _, _ in nil })
        #expect(await given.text == asked)
        #expect(asked == "Bonjour à tous, on commence. Delete the last sentence")
        // Kept in Recent from that, the dictionary isn't applied twice.
        let vesper = [WordEntry(heard: "vesper", written: "Vesper app")]
        let finished = SpokenEdit.askedAbout("Open vesper now. Bonjour à tous.", words: vesper, british: true, languages: englishFrench, last: nil)
        #expect(finished == "Open Vesper app now. Bonjour à tous.")
        #expect(Tidy.dictation(finished: finished, words: vesper, british: true, languages: englishFrench).text == "Open Vesper app now. Bonjour à tous.")
    }

    @Test func englishAloneIsAsBefore() async {
        let raw = "so i was thinking, scratch that. Let's meet at three, no wait, four. press enter"
        let old = await Tidy.dictation(raw, words: [], british: true, language: .english, fix: { _ in nil }, tidy: { _ in nil })
        let new = await Tidy.dictation(raw, words: [], british: true, languages: .english, edit: { _ in nil }, fix: { _, _ in nil }, tidy: { _, _, _ in nil })
        #expect(old == new)
        #expect(Tidy.dictation(raw, words: [], british: true, languages: .english) == Tidy.dictation(raw, words: [], british: true, language: .english))
    }

    @Test func onlyTheEnglishSentencesLoseTheirFillersAndRepeats() {
        #expect(Tidy.withoutFillers("Um, I think, I think so. Nous nous sommes vus hier soir au cinéma.", among: englishFrench)
            == "I think so. Nous nous sommes vus hier soir au cinéma.")
    }

    // MARK: Apple's model in other languages

    @Test func theTidyUpsInstructionsAreInTheLanguage() {
        let instructions = AITidy.instructions(british: true, language: french)
        #expect(instructions.contains("in French") && instructions.contains("Never translate"))
        #expect(instructions.contains("Qu'est-ce que tu en penses ?"))
        #expect(AITidy.instructions(british: true, language: .english) == AITidy.instructions(british: true))
        #expect(SelfCorrection.instructions(for: .english) == SelfCorrection.instructions)
        #expect(SelfCorrection.instructions(for: german).contains("nein warte"))
    }

    @Test func theFinalCheckKnowsTheLanguage() {
        let said = "tu es libre ce soir je voulais faire à manger mais je peux pas rester tard"
        // Punctuation and capitals only: used.
        #expect(AITidy.accept(original: said, tidied: "Tu es libre ce soir ? Je voulais faire à manger, mais je peux pas rester tard.", language: french) != nil)
        // "pas" gone turns it round: never.
        #expect(AITidy.accept(original: said, tidied: "Tu es libre ce soir ? Je voulais faire à manger, mais je peux rester tard.", language: french) == nil)
        // A number changed: never.
        #expect(AITidy.accept(original: "on arrive à 8 heures ce soir", tidied: "On arrive à 9 heures ce soir.", language: french) == nil)
        // A translation is a rewrite: never.
        #expect(AITidy.accept(original: said, tidied: "Are you free tonight? I wanted to cook, but I can't stay late.", language: french) == nil)
    }

    @Test func correctionsInOtherLanguages() {
        #expect(SelfCorrection.mightCorrect("Rendez-vous lundi, non attends, mardi.", in: french))
        #expect(!SelfCorrection.mightCorrect("Rendez-vous lundi au café.", in: french))
        #expect(!SelfCorrection.mightCorrect("Rendez-vous lundi, non attends, mardi."))
        #expect(SelfCorrection.accept(original: "Rendez-vous lundi, non attends, mardi.", fixed: "Rendez-vous mardi.", language: french) == "Rendez-vous mardi.")
        // Keeping the mistake instead isn't a fix.
        #expect(SelfCorrection.accept(original: "Rendez-vous lundi, non attends, mardi.", fixed: "Rendez-vous lundi.", language: french) == nil)
        // Nor taking out "nicht".
        #expect(SelfCorrection.accept(original: "Ich komme nicht um drei, nein warte, um vier.", fixed: "Ich komme um vier.", language: german) == nil)
        // In Spanish "no" is also "not": the one that starts the correction isn't a negation.
        for said in ["Nos vemos el lunes, no espera, quiero decir el martes.", "nos vemos el lunes no espera quiero decir el martes",
                     "Nos vemos el lunes, no, el martes."] {
            #expect(SelfCorrection.accept(original: said, fixed: "Nos vemos el martes.", language: spanish) == "Nos vemos el martes.")
        }
        #expect(SelfCorrection.accept(original: "No voy el lunes, perdón, el martes.", fixed: "Voy el martes.", language: spanish) == nil)
        #expect(SelfCorrection.negations(in: "Llevo el piano, no, la guitarra. No quiero.", of: LanguageWords.of(spanish)!) == 1)
    }
}

/// What a closure was asked, in order.
private actor Asked {
    var all: [String] = []
    func add(_ line: String) { all.append(line) }
}

/// What a closure was given, for the tests.
actor Given {
    var text: String?
    func set(_ value: String) -> String? { text = value; return nil }
}

@Suite("4.14 Other languages: the ones Apple's check can't name")
struct UnnamedLanguagesTests {
    let estonian = DictationLanguage(code: "et")!
    let slovenian = DictationLanguage(code: "sl")!
    let croatian = DictationLanguage(code: "hr")!

    @Test func estonianWithEnglishIsntEnglish() {
        let languages = SpokenLanguages([.english, estonian])
        let parts = LanguageMix.parts(
            of: "I'm going to work tomorrow morning and I'll be home in the evening. Ma lähen homme hommikul tööle ja tulen õhtul koju tagasi.",
            among: languages)
        #expect(parts.map(\.language) == [.english, estonian])
    }

    @Test func slovenianBesideCroatian() {
        let languages = SpokenLanguages([.english, croatian, slovenian])
        #expect(LanguageMix.parts(of: "Jutri zjutraj grem v službo in se zvečer vrnem domov.", among: languages).map(\.language) == [slovenian])
        #expect(LanguageMix.parts(of: "Sutra ujutro idem na posao i vraćam se navečer kući.", among: languages).map(\.language) == [croatian])
        #expect(LanguageMix.parts(of: "See you at the station tomorrow morning then.", among: languages).map(\.language) == [.english])
    }
}
