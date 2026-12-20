import Foundation
import SwiftEmbed

public struct Numerals: Sendable {
    struct Language: Decodable, Sendable {
        let numbers: [Int: [String]]
        let scales: [Int: [String]]
        let one: [String]
        let joins: [Int: [String]]
        let preserveLetters: [String]?
        var romanPlaces: [[String]]?
        let romanMinLength: Int?
        var letterNames: [String: [String]]?
        let pairs: Bool?
        let marks: [String: [String]]?
        let elideZeroAfter: [String]?
        let groups: [String]?
        let ordinal: Ordinal?
        let signs: [String: [String]]?
    }

    struct Ordinal: Decodable, Sendable {
        let stems: [Int: [String]]?
        let endings: [String]
        let marks: [String]
    }

    struct Readings: Sendable {
        let longest: Int
        private let parted: Automaton
        private let spoken: Automaton
        private let sections: [Automaton]

        private let language: Language

        init(_ parts: [Said], literal: Said, language: Language) {
            self.language = language
            longest = Said.all(parts).longest
            parted = Automaton(literal, keepingPauses: true)
            spoken = Automaton(literal, keepingPauses: false)
            sections =
                language.letterNames != nil && parts.count > 1
                ? parts.map { Automaton($0, keepingPauses: false) } : []
        }

        func says(_ words: String) -> Bool {
            let tokens = words.split(whereSeparator: { $0.isWhitespace }).map {
                language.readingForm(TranscriptAligner.normalize(String($0)))
            }.filter { !$0.isEmpty }
            if spoken.accepts(tokens.joined()) { return true }
            guard !sections.isEmpty, tokens.count >= sections.count else { return false }
            var starts: Set<Int> = [0]
            for section in sections {
                var ends = Set<Int>()
                for start in starts {
                    var text = ""
                    for index in start..<tokens.count {
                        text += tokens[index]
                        if section.accepts(text) { ends.insert(index + 1) }
                    }
                }
                starts = ends
            }
            return starts.contains(tokens.count)
        }

        func shares(with other: Readings) -> Bool {
            parted.meets(other.parted)
        }
    }

    static let languages: [String: Language] = Embedded.getYAML(Bundle.module, path: "numbers.yaml")

    let language: Language
    private let code: String
    let limit: Int

    public init?(language code: String) {
        self.init(language: code, romanAndLetterCodes: false)
    }

    public init?(language code: String, romanAndLetterCodes: Bool) {
        guard var language = Self.languages[code] else { return nil }
        if !romanAndLetterCodes {
            language.romanPlaces = nil
            language.letterNames = nil
        }
        self.code = code
        precondition(!language.scales.isEmpty, "a language says its numbers up to a scale")
        precondition(
            language.pairs != true || language.scales[Self.hundred] != nil,
            "pairs say two zeros as the scale of 100"
        )
        self.language = language
        limit = Self.thousand * (language.scales.keys.max() ?? 1)
    }

    public static var languageCodes: [String] { languages.keys.sorted() }

    /// Whether one token is a cardinal, ordinal or signed number in this language.
    public func isNumber(_ word: String) -> Bool {
        if let runs = Self.runs(of: decimal(word)) {
            guard case .figures = runs.first else { return false }
            if runs.count == 2, case let .letters(mark) = runs[1] {
                guard language.ordinal?.marks.contains(Self.plain(mark)) == true else {
                    return false
                }
            } else if runs.count != 1 {
                return false
            }
            return readings(of: word) != nil
        }
        let text = language.readingForm(TranscriptAligner.normalize(word))
        return !text.isEmpty && Self.numberWords[code]?.accepts(text) == true
    }

    private static let numberWords = Dictionary(
        uniqueKeysWithValues: languageCodes.compactMap { code -> (String, Automaton)? in
            guard let numbers = Numerals(language: code) else { return nil }
            let language = numbers.language
            let values = Set(0...99).union(language.numbers.keys).union(language.scales.keys)
            let cardinal = Said.any(values.compactMap(numbers.cardinal))
            var forms = [cardinal]
            if let ordinal = language.ordinal, let words = numbers.ordinal(cardinal, ordinal) {
                forms.append(words)
            }
            return (code, Automaton(.any(forms), keepingPauses: false))
        }
    )

    public func reads(_ token: String, as words: String) -> Bool {
        readings(of: token)?.says(words) == true
    }

    public func agree(_ written: String, _ said: String) -> Bool {
        let left = TranscriptAligner.normalize(written)
        let right = TranscriptAligner.normalize(said)
        if left == right { return true }
        switch (readings(of: written), readings(of: said)) {
        case let (.some(one), .some(other)):
            return one.shares(with: other)
        case let (.some(one), .none):
            return !Self.hasFigures(right) && one.says(said)
        case let (.none, .some(other)):
            return !Self.hasFigures(left) && other.says(written)
        case (.none, .none):
            return false
        }
    }

    func readings(of token: String) -> Readings? {
        guard let runs = Self.runs(of: decimal(token)) else { return nil }
        var literals: [Said] = []
        var parts: [Said] = []
        var index = 0
        while index < runs.count {
            switch runs[index] {
            case let .figures(groups, marks, sign):
                var ordinalOnly = false
                if index + 1 < runs.count, case let .letters(next) = runs[index + 1],
                    let ordinal = language.ordinal,
                    ordinal.marks.contains(where: {
                        !$0.isEmpty && Self.plain($0) == Self.plain(next)
                    })
                {
                    ordinalOnly = true
                    index += 1
                }
                guard let said = number(groups, marks: marks, ordinalOnly: ordinalOnly, sign: sign)
                else {
                    return nil
                }
                literals.append(said)
                parts.append(said)
            case let .letters(letters):
                let literal = Said.word(language.readingForm(letters), words: 1, value: 0)
                literals.append(literal)
                parts.append(codeLetters(letters, literal: literal))
            }
            index += 1
        }
        return Readings(parts, literal: .all(literals), language: language)
    }

    private func number(
        _ groups: [String],
        marks: [String],
        ordinalOnly: Bool,
        sign: String?
    ) -> Said? {
        let found: Said?
        if marks.isEmpty {
            found = figures(groups[0])
        } else {
            found = Self.either(
                [
                    grouped(groups, marks: marks),
                    marked(groups, marks: marks),
                    groupedThenMarked(groups, marks: marks)
                ].compactMap(\.self)
            )
        }
        guard let cardinal = found else { return nil }
        var options: [Said] = []
        if let ordinal = language.ordinal {
            if !ordinalOnly { options.append(cardinal) }
            if ordinalOnly || ordinal.marks.contains(""), let made = self.ordinal(cardinal, ordinal)
            {
                options.append(made)
            }
        } else if !ordinalOnly {
            options.append(cardinal)
        }
        guard let said = Self.either(options) else { return nil }
        guard let sign else { return said }
        guard let forms = language.signs?[sign] else { return nil }
        return .all([said, words(forms, value: 0)])
    }

    func figures(_ digits: String) -> Said? {
        let zeros = digits.prefix { $0 == "0" }.count
        let leading = min(zeros, digits.count - 1)
        let rest = String(digits.dropFirst(leading))
        guard rest.count <= String(limit).count, let value = Int(rest), value < limit,
            let said = cardinal(value)
        else { return nil }
        var number = said
        if language.pairs == true, (Self.hundred..<Self.yearsEnd).contains(value), rest.count >= 3,
            let paired = pairs(rest)
        {
            number = .any([said, paired])
        }
        guard leading > 0 else { return number }
        let zero = (language.numbers[0] ?? []).map {
            Said.word(
                String(repeating: Self.plain($0), count: leading),
                words: Self.count($0) * leading,
                value: 0
            )
        }
        return .all([.any(zero), number])
    }

    private func pairs(_ digits: String) -> Said? {
        let head = String(digits.dropLast(2))
        let tail = String(digits.suffix(2))
        guard let first = Int(head).flatMap(cardinal) else { return nil }
        let after: Said?
        if tail == "00" {
            after = language.scales[Self.hundred].map { words($0, value: Self.hundred) }
        } else {
            after = figures(tail)
        }
        return after.map { .all([first, $0]) }
    }

    static func plain(_ form: String) -> String {
        TranscriptAligner.fold(TranscriptAligner.normalize(form))
    }

    static func count(_ form: String) -> Int {
        form.split(separator: " ").count
    }

    static let pause = "|"
    static let pair = 2
    static let groupSize = 3
    static let hundred = 100
    private static let thousand = 1000
    private static let yearsEnd = 10_000
}
