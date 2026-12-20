import Foundation
import Testing

@testable import ReadAlign

struct NumberCase: Codable, CustomTestStringConvertible {
    let language: String
    let figures: String
    let words: String
    let reads: Bool

    var testDescription: String {
        "\(language) \(figures) \(reads ? "reads" : "does not read") \(words)"
    }
}

struct NumberSection: Codable {
    let section: String
    let cases: [NumberCase]
}

struct NumberFile: Codable {
    let tests: [NumberSection]
}

struct NumberTests {
    struct Phrase: Codable {
        let language: String
        let text: String
        let figures: String
    }

    @Test(arguments: Corpus.load("figures.yaml", as: [Phrase].self))
    func writesFigures(_ sample: Phrase) throws {
        let numbers = try #require(Numerals(language: sample.language))
        #expect(numbers.figures(in: sample.text) == sample.figures)
    }

    struct Word: Codable {
        let language: String
        let word: String
        let values: Set<Int>
    }

    @Test(arguments: Corpus.load("number-words.yaml", as: [Word].self))
    func recognizesNumbers(_ sample: Word) throws {
        let numbers = try #require(Numerals(language: sample.language))
        #expect(numbers.values(sample.word) == sample.values)
    }

    static let cases: [NumberCase] = Corpus.load("number_tests.yaml", as: NumberFile.self)
        .tests
        .flatMap(\.cases)

    @Test func extendedReadingsAreOptional() throws {
        let strict = try #require(Numerals(language: "spa"))
        let extended = try #require(Numerals(language: "spa", romanAndLetterCodes: true))
        #expect(extended.values("XIX") == [19])
        #expect(extended.values("B2").isEmpty)
        #expect(!strict.agree("XIX", "diecinueve"))
        #expect(!strict.agree("D2", "de dos"))
        #expect(extended.agree("D2", "de dos"))
        #expect(!extended.agree("D2", "dedos"))
        #expect(extended.agree("XIX", "xix"))
    }

    @Test(arguments: cases)
    func readsAsTheCorpusSays(numberCase: NumberCase) throws {
        let numerals = try #require(
            Numerals(language: numberCase.language, romanAndLetterCodes: true)
        )
        #expect(numerals.reads(numberCase.figures, as: numberCase.words) == numberCase.reads)
    }

    @Test(arguments: Numerals.languageCodes)
    func everyLanguageSaysEveryNumberUpToItsLimit(code: String) throws {
        let numerals = try #require(Numerals(language: code))
        for value in stride(from: 0, to: numerals.limit, by: 997) {
            #expect(numerals.cardinal(value) != nil, "\(code) \(value)")
        }
    }

    @Test func anOrdinalWithThousandsOfUnsaidGroupsReads() throws {
        let numerals = try #require(Numerals(language: "eng"))
        let token = "1" + String(repeating: ":00", count: 3000) + "th"
        #expect(numerals.reads(token, as: "first"))
    }

    @Test func aLanguageNotListedHasNoNumerals() {
        #expect(Numerals(language: "xxx") == nil)
    }
}
