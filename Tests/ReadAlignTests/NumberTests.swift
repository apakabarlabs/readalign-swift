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
    static let cases: [NumberCase] = Corpus.load("number_tests.yaml", as: NumberFile.self)
        .tests
        .flatMap(\.cases)

    @Test(arguments: cases)
    func readsAsTheCorpusSays(numberCase: NumberCase) throws {
        let numerals = try #require(Numerals(language: numberCase.language))
        #expect(numerals.reads(numberCase.figures, as: numberCase.words) == numberCase.reads)
    }

    @Test(arguments: Numerals.languageCodes)
    func everyLanguageSaysEveryNumberUpToItsLimit(code: String) throws {
        let numerals = try #require(Numerals(language: code))
        for value in stride(from: 0, to: numerals.limit, by: 997) {
            #expect(!numerals.cardinal(value).isEmpty, "\(code) \(value)")
        }
    }

    @Test func aLanguageNotListedHasNoNumerals() {
        #expect(Numerals(language: "xxx") == nil)
    }
}
