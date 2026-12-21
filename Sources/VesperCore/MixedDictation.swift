import Foundation

// The languages you speak (SPEC.md 4.14): a dictation in English alone goes through every English
// step as before. Anything else is cut into parts, one for each run of sentences in one language
// (`LanguageMix`): English parts get the English steps, the others their own (sounds like "euh"
// taken out, the dictionary, and Apple's model in the languages it knows), and then the layout
// (line breaks, emails, the tone and snippets) goes over the whole.

extension Tidy {
    /// Without Apple's model: for Type as I speak, Recent and the iPhone keyboard's words as you talk.
    public static func dictation(
        _ raw: String, words: [WordEntry], snippets: [Snippet] = [], british: Bool, languages: SpokenLanguages,
        last: DictationLanguage? = nil, email: Bool = false, style: WritingStyle = .normal, before: String? = nil
    ) -> Dictation {
        if languages.only?.isEnglish == true {
            return dictation(raw, words: words, snippets: snippets, british: british, language: .english, email: email, style: style, before: before)
        }
        let parts = LanguageMix.parts(of: raw, among: languages, last: last)
        var pressEnter = false
        let texts = parts.enumerated().map { index, part in
            guard part.language.isEnglish else { return inLanguage(part.text, part.language, words: words) }
            let (text, enter) = marks(finish(part.text, words: words, british: british), words: words, british: british)
            // "Press enter" only counts at the very end of the dictation.
            if index == parts.count - 1 { pressEnter = enter }
            return text
        }
        return Dictation(
            text: laidOut(texts, parts: parts, words: words, snippets: snippets, british: british, email: email, style: style, before: before),
            pressEnter: pressEnter)
    }

    /// The same, for text that has already been through `finishedParts`, as a spoken edit's `edit`
    /// is given it: only the marks and the layout, so the dictionary isn't applied twice ("vesper ->
    /// Vesper app" would give "Vesper app app").
    public static func dictation(
        finished: String, words: [WordEntry], snippets: [Snippet] = [], british: Bool, languages: SpokenLanguages,
        last: DictationLanguage? = nil, email: Bool = false, style: WritingStyle = .normal, before: String? = nil
    ) -> Dictation {
        if languages.only?.isEnglish == true {
            return dictation(finished: finished, words: words, snippets: snippets, british: british, language: .english, email: email, style: style, before: before)
        }
        let parts = LanguageMix.parts(of: finished, among: languages, last: last)
        var pressEnter = false
        let texts = parts.enumerated().map { index, part in
            guard part.language.isEnglish else { return part.text }
            let (text, enter) = marks(part.text, words: words, british: british)
            if index == parts.count - 1 { pressEnter = enter }
            return text
        }
        return Dictation(
            text: laidOut(texts, parts: parts, words: words, snippets: snippets, british: british, email: email, style: style, before: before),
            pressEnter: pressEnter)
    }

    /// With Apple's model. `edit` asks about spoken edits ("delete all that") over the whole
    /// dictation, whatever its languages; `fix` (the "no wait" fix) and `tidy` (the AI tidy-up) are
    /// asked about each part in its own language, and return nil to keep it as it is. `tidy` is told
    /// whether it's the first part, as only that one follows the text before the cursor.
    public static func dictation(
        _ raw: String, words: [WordEntry], snippets: [Snippet] = [], british: Bool, languages: SpokenLanguages,
        last: DictationLanguage? = nil, email: Bool = false, style: WritingStyle = .normal, before: String? = nil,
        edit: @Sendable (String) async -> String?, fix: @Sendable (String, DictationLanguage) async -> String?,
        tidy: @Sendable (_ text: String, _ language: DictationLanguage, _ first: Bool) async -> String?
    ) async -> Dictation {
        if languages.only?.isEnglish == true {
            return await dictation(
                raw, words: words, snippets: snippets, british: british, language: .english, email: email, style: style, before: before,
                fix: { finished in
                    let edited = await edit(finished)
                    return await fix(edited ?? finished, .english) ?? edited
                },
                tidy: { await tidy($0, .english, true) })
        }
        var parts = finishedParts(raw, words: words, british: british, languages: languages, last: last)
        if let edited = await edit(whole(parts)) {
            parts = LanguageMix.parts(of: edited, among: languages, last: last)
        }
        var texts: [String] = []
        var pressEnter = false
        for (index, part) in parts.enumerated() {
            // Only the first part with words follows the text before the cursor.
            let first = texts.allSatisfy(\.isEmpty)
            if part.language.isEnglish {
                let (text, enter) = await englishBody(
                    part.text, words: words, british: british, fix: { await fix($0, .english) }, tidy: { await tidy($0, .english, first) })
                if index == parts.count - 1 { pressEnter = enter }
                texts.append(text)
            } else {
                var text = part.text
                if let fixed = await fix(text, part.language) { text = fixed }
                // The dictionary again, as in English, but only entries that can't change their own text.
                if !text.isEmpty, let tidied = await tidy(text, part.language, first) { text = WordList.apply(WordList.safeToRepeat(words), to: tidied) }
                texts.append(text)
            }
        }
        return Dictation(
            text: laidOut(texts, parts: parts, words: words, snippets: snippets, british: british, email: email, style: style, before: before),
            pressEnter: pressEnter)
    }

    /// A part in another language: single spaces, a capital to start, its sounds like "euh" taken
    /// out (`LanguageWords.fillers`) and the dictionary.
    static func inLanguage(_ raw: String, _ language: DictationLanguage, words: [WordEntry]) -> String {
        let fillers = LanguageWords.of(language)?.fillers ?? []
        return WordList.apply(words, to: started(fillers.isEmpty ? raw : Fillers.remove(from: started(raw), among: fillers)))
    }

    /// Each part, finished as `edit` sees it: English by the English rules, the others in their own way.
    static func finishedParts(
        _ raw: String, words: [WordEntry], british: Bool, languages: SpokenLanguages, last: DictationLanguage?
    ) -> [LanguageMix.Part] {
        LanguageMix.parts(of: raw, among: languages, last: last).map { part in
            LanguageMix.Part(
                part.language,
                part.language.isEnglish
                    ? ScratchThat.apply(finish(part.text, words: words, british: british), sentencesOnly: true)
                    : inLanguage(part.text, part.language, words: words))
        }
    }

    static func whole(_ parts: [LanguageMix.Part]) -> String { parts.map(\.text).filter { !$0.isEmpty }.joined(separator: " ") }

    /// The parts back together, then line breaks, emails, the tone and snippets over the whole.
    static func laidOut(
        _ texts: [String], parts: [LanguageMix.Part], words: [WordEntry], snippets: [Snippet], british: Bool, email: Bool,
        style: WritingStyle, before: String?
    ) -> String {
        var languages: [DictationLanguage] = []
        for part in parts where !languages.contains(part.language) { languages.append(part.language) }
        return layout(
            texts.filter { !$0.isEmpty }.joined(separator: " "), words: words, snippets: snippets, british: british, style: style,
            email: email, before: before, languages: languages.isEmpty ? [.english] : languages)
    }

    /// "Um" and words said twice taken out of the English sentences only (SPEC.md 4.14).
    public static func withoutFillers(_ text: String, among languages: SpokenLanguages) -> String {
        if let only = languages.only { return withoutFillers(text, in: only) }
        guard languages.hasEnglish else { return text }
        return LanguageMix.parts(of: text, among: languages)
            .map { $0.language.isEnglish ? withoutFillers($0.text, in: .english) : $0.text }
            .joined(separator: " ")
    }
}

extension SpokenEdit {
    /// What the iPhone asks about in a dictation in more than one language: the whole of it as
    /// `Tidy.dictation`'s `edit` gets it, so the change is made to the same words (SPEC.md 4.13).
    public static func askedAbout(
        _ raw: String, words: [WordEntry], british: Bool, languages: SpokenLanguages, last: DictationLanguage?
    ) -> String {
        Tidy.whole(Tidy.finishedParts(raw, words: words, british: british, languages: languages, last: last))
    }
}
