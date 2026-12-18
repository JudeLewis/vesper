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

    @Test func everyLanguageUltraHears() {
        #expect(DictationLanguage.others.count == 24)
        #expect(Set(DictationLanguage.all.map(\.id)).count == 25)
        #expect(!DictationLanguage.others.contains { $0.isEnglish })
        // In the order of their names in English, as most people looking for one will know it.
        #expect(DictationLanguage.others.map(\.inEnglish) == DictationLanguage.others.map(\.inEnglish).sorted())
    }

    @Test func onlyEnglishCanUseBark() {
        #expect(!DictationLanguage.english.needsUltra)
        #expect(DictationLanguage.others.allSatisfy { $0.needsUltra })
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
        let lines = { (language: DictationLanguage) in
            Feedback.details(
                app: "0.4", system: "macOS", version: "27.2", model: "Mac16,10", ai: .on, speech: "Ultra (ultra)", aiTidy: false,
                british: true, language: language
            ).map { "\($0.0): \($0.1)" }
        }
        #expect(!lines(.english).contains { $0.hasPrefix("Language") })
        #expect(lines(german).last == "Language: German")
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
