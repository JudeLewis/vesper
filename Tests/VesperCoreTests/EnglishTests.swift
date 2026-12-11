import Foundation
import Testing
@testable import VesperCore

@Suite("4.1 UK or US English")
struct EnglishTests {
    private func us(_ said: String) -> String { Tidy.dictation(said, words: [], british: false).text }
    private func uk(_ said: String) -> String { Tidy.dictation(said, words: [], british: true).text }

    @Test func theRegionPicksTheFirstChoice() {
        #expect(English.britishByDefault(region: "GB"))
        #expect(English.britishByDefault(region: "AU"))
        #expect(English.britishByDefault(region: "IE"))
        #expect(!English.britishByDefault(region: "US"))
        #expect(!English.britishByDefault(region: "us"))
        #expect(!English.britishByDefault(region: "PR"))
        #expect(English.britishByDefault(region: nil))
    }

    @Test func aCopyInUseBeforeTheChoiceKeepsUKEnglish() {
        #expect(English.startingChoice(region: "US", usedBefore: true))
        #expect(!English.startingChoice(region: "US", usedBefore: false))
        #expect(English.startingChoice(region: "GB", usedBefore: false))
    }

    @Test func usSpellingIsKept() {
        #expect(us("I realized my favorite color is gray.") == "I realized my favorite color is gray.")
        #expect(uk("I realized my favorite color is gray.") == "I realised my favourite colour is grey.")
    }
}

@Suite("4.3 Tidying: dollars and pounds")
struct MoneyTests {
    private func us(_ said: String) -> String { WrittenNumbers.apply(to: said, british: false) }
    private func uk(_ said: String) -> String { WrittenNumbers.apply(to: said, british: true) }

    @Test func dollarsAreDollarsInBoth() {
        for written in [us, uk] {
            #expect(written("It costs fifty dollars") == "It costs $50")
            #expect(written("about twelve thousand dollars a year") == "about $12,000 a year")
            #expect(written("It's 20 dollars each") == "It's $20 each")
            #expect(written("a twenty dollar bill") == "a $20 bill")
            #expect(written("It costs a hundred dollars") == "It costs $100")
        }
    }

    @Test func poundsInTheUSAreMoneyOnlyWhenSpent() {
        #expect(us("It cost twenty pounds") == "It cost £20")
        #expect(us("I paid about fifty pounds for it") == "I paid about £50 for it")
        #expect(us("It weighed twenty pounds") == "It weighed twenty pounds")
        #expect(us("I lost twenty pounds") == "I lost twenty pounds")
        #expect(us("The baby is twelve pounds now") == "The baby is twelve pounds now")
        #expect(us("It's 20 pounds") == "It's 20 pounds")
        #expect(us("It cost 20 pounds") == "It cost £20")
    }

    @Test func poundsInTheUKAreMoneyUnlessWeighed() {
        #expect(uk("It cost twenty pounds") == "It cost £20")
        #expect(uk("It was twelve thousand pounds") == "It was £12,000")
        #expect(uk("It weighed twenty pounds") == "It weighed twenty pounds")
        #expect(uk("I lost 20 pounds") == "I lost 20 pounds")
        #expect(uk("It's 20 pounds each") == "It's £20 each")
    }
}

@Suite("4.6 Spoken commands: period in US English")
struct PeriodTests {
    private func us(_ said: String) -> String { Tidy.dictation(said, words: [], british: false).text }
    private func uk(_ said: String) -> String { Tidy.dictation(said, words: [], british: true).text }

    @Test func periodEndsASentence() {
        #expect(us("I paid twenty dollars for the color printer period") == "I paid $20 for the color printer.")
        #expect(us("That's final, period.") == "That's final.")
        #expect(us("We're done period. See you tomorrow.") == "We're done. See you tomorrow.")
        #expect(us("Thanks period new paragraph Bye") == "Thanks.\n\nBye")
    }

    @Test func periodAsAWordStays() {
        #expect(us("It was a difficult period.") == "It was a difficult period.")
        #expect(us("The trial period ends on Friday.") == "The trial period ends on Friday.")
        #expect(us("We had a fun period") == "We had a fun period")
        #expect(us("The period of the pendulum is two seconds.") == "The period of the pendulum is two seconds.")
    }

    @Test func inTheUKPeriodIsAlwaysAWord() {
        #expect(uk("The printer is broken period") == "The printer is broken period")
    }

    @Test func literalPeriodWritesTheWord() {
        #expect(us("Type the word literal period") == "Type the word period")
    }
}

@Suite("4.5 Snippets: US dates and times")
struct USSnippetTests {
    @Test func datesAndTimesTheAmericanWay() throws {
        var parts = DateComponents()
        (parts.year, parts.month, parts.day, parts.hour, parts.minute) = (2026, 11, 18, 14, 5)
        let now = try #require(Calendar.current.date(from: parts))
        #expect(Snippets.fill("{date}", british: false, now: now) == "November 18, 2026")
        #expect(Snippets.fill("{time}", british: false, now: now) == "2:05\u{202F}PM" || Snippets.fill("{time}", british: false, now: now) == "2:05 PM")
        #expect(Snippets.fill("Due {tomorrow}", british: false, now: now) == "Due November 19, 2026")
        #expect(Snippets.fill("{date} at {time}", british: true, now: now) == "18 November 2026 at 14:05")
    }
}

@Suite("4.11 AI tidy-up: US English")
struct AITidyEnglishTests {
    @Test func theInstructionsSayWhichEnglish() {
        let us = AITidy.instructions(british: false)
        #expect(us.contains("American English spelling"))
        #expect(us.contains("$50"))
        #expect(!us.contains("British"))
        #expect(!us.contains("£"))
        let uk = AITidy.instructions(british: true)
        #expect(uk.contains("British English spelling, no Oxford comma"))
        #expect(uk.contains("£50"))
        #expect(CommandMode.instructions(british: false).contains("American English"))
    }

    @Test func dollarsWrittenAsDigitsAreAccepted() {
        #expect(AITidy.accept(original: "it costs fifty dollars and takes three weeks", tidied: "It costs $50 and takes three weeks.") != nil)
        #expect(AITidy.accept(original: "it costs fifty dollars", tidied: "It costs $15.") == nil)
    }

    @Test func aWeightNeverBecomesMoney() {
        #expect(AITidy.accept(original: "the box weighed twenty pounds", tidied: "The box weighed £20.") == nil)
        #expect(AITidy.accept(original: "the box weighed twenty pounds", tidied: "The box weighed 20 pounds.") != nil)
        #expect(AITidy.accept(original: "the ticket was twenty pounds", tidied: "The ticket was £20.") != nil)
        #expect(AITidy.accept(original: "can you lend me a five pound note", tidied: "Can you lend me a £5 note?") != nil)
    }
}

@Suite("4.4 Pasting: when the clipboard goes back")
struct ClipboardTimingTests {
    @Test func backJustAfterTheAppTakesIt() {
        #expect(ClipboardTiming.restoreAfter(taken: 0.05) == 0.6)
        #expect(abs(ClipboardTiming.restoreAfter(taken: 2) - 2.1) < 0.0001)
        #expect(ClipboardTiming.restoreAfter(taken: nil) == 5)
        #expect(ClipboardTiming.restoreAfter(taken: 9) == 5)
    }

    @Test func aPasswordIsNeverPutBack() {
        #expect(ClipboardRestore.putsBack([["public.utf8-plain-text"], ["public.png"]]))
        #expect(ClipboardRestore.putsBack([]))
        #expect(!ClipboardRestore.putsBack([["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]]))
        #expect(!ClipboardRestore.putsBack([["public.png"], ["org.nspasteboard.ConcealedType", "public.utf8-plain-text"]]))
    }
}
