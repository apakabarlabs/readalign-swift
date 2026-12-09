import Foundation
import SwiftEmbed

public struct Numerals: Sendable {
    struct Language: Decodable, Sendable {
        let numbers: [Int: [String]]
        let scales: [Int: [String]]
        let one: [String]
        let joins: [Int: [String]]
        let pairs: Bool?
        let marks: [String: [String]]?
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
        let parted: Set<String>
        let said: Set<String>
        let longest: Int

        init(parted: Set<String>, longest: Int) {
            self.parted = parted
            said = Set(parted.map { $0.replacingOccurrences(of: Numerals.pause, with: "") })
            self.longest = longest
        }
    }

    struct Saying: Hashable {
        let head: String
        let last: String
        let value: Int
        let words: Int

        var whole: String { head + last }
    }

    static let languages: [String: Language] = Embedded.getYAML(Bundle.module, path: "numbers.yaml")

    let language: Language
    let limit: Int

    public init?(language code: String) {
        guard let language = Self.languages[code] else { return nil }
        self.init(language)
    }

    init(_ language: Language) {
        precondition(!language.scales.isEmpty, "a language says its numbers up to a scale")
        precondition(
            language.pairs != true || language.scales[Self.hundred] != nil,
            "pairs say two zeros as the scale of 100"
        )
        self.language = language
        limit = Self.thousand * (language.scales.keys.max() ?? 1)
    }

    public static var languageCodes: [String] { languages.keys.sorted() }

    public func reads(_ token: String, as words: String) -> Bool {
        guard let readings = readings(of: token) else { return false }
        return readings.said.contains(Self.plain(words))
    }

    public func agree(_ written: String, _ said: String) -> Bool {
        let left = TranscriptAligner.normalize(written)
        let right = TranscriptAligner.normalize(said)
        if left == right { return true }
        switch (readings(of: written), readings(of: said)) {
        case let (.some(one), .some(other)):
            return !one.parted.isDisjoint(with: other.parted)
        case let (.some(one), .none):
            return !Self.hasFigures(right) && one.said.contains(Self.plain(said))
        case let (.none, .some(other)):
            return !Self.hasFigures(left) && other.said.contains(Self.plain(written))
        case (.none, .none):
            return false
        }
    }

    func readings(of token: String) -> Readings? {
        guard let runs = Self.runs(of: token) else { return nil }
        var sayings: Set<Saying> = [Saying(head: "", last: "", value: 0, words: 0)]
        var index = 0
        while index < runs.count {
            let options: [Saying]
            switch runs[index] {
            case let .figures(groups, marks, sign):
                var ordinalOnly = false
                if index + 1 < runs.count, case let .letters(next) = runs[index + 1],
                    let ordinal = language.ordinal,
                    ordinal.marks.contains(where: { !$0.isEmpty && Self.plain($0) == next })
                {
                    ordinalOnly = true
                    index += 1
                }
                guard let said = number(groups, marks: marks, ordinalOnly: ordinalOnly, sign: sign) else {
                    return nil
                }
                options = said
            case let .letters(letters):
                options = [Saying(head: "", last: letters, value: 0, words: 1)]
            }
            sayings = Set(sayings.flatMap { before in
                options.map { option in
                    Saying(
                        head: before.whole + option.head,
                        last: option.last,
                        value: option.value,
                        words: before.words + option.words
                    )
                }
            })
            index += 1
        }
        guard !sayings.isEmpty else { return nil }
        return Readings(
            parted: Set(sayings.map(\.whole)),
            longest: sayings.map(\.words).max() ?? 0
        )
    }

    private func number(_ groups: [String], marks: [String], ordinalOnly: Bool, sign: String?) -> [Saying]? {
        var cardinal = Set<Saying>()
        if marks.isEmpty {
            cardinal.formUnion(figures(groups[0]))
        } else {
            if let grouped = grouped(groups, marks: marks) { cardinal.formUnion(grouped) }
            if let marked = marked(groups, marks: marks) { cardinal.formUnion(marked) }
        }
        guard !cardinal.isEmpty else { return nil }
        var said: [Saying] = []
        if let ordinal = language.ordinal {
            if !ordinalOnly {
                said.append(contentsOf: cardinal)
            }
            if ordinalOnly || ordinal.marks.contains("") {
                said.append(contentsOf: cardinal.flatMap { ordinals(of: $0, ordinal) })
            }
        } else {
            guard !ordinalOnly else { return nil }
            said.append(contentsOf: cardinal)
        }
        guard let sign else { return said }
        guard let forms = language.signs?[sign] else { return nil }
        return said.flatMap { saying in
            forms.map { form in
                Saying(
                    head: saying.whole,
                    last: Self.plain(form),
                    value: saying.value,
                    words: saying.words + Self.count(form)
                )
            }
        }
    }

    private func ordinals(of saying: Saying, _ ordinal: Ordinal) -> [Saying] {
        let stems = ordinal.stems?[saying.value].map { $0.map(Self.plain) } ?? [saying.last]
        return stems.flatMap { stem in
            ordinal.endings.map { ending in
                Saying(head: saying.head, last: stem + Self.plain(ending), value: saying.value, words: saying.words)
            }
        }
    }

    private func grouped(_ groups: [String], marks: [String]) -> Set<Saying>? {
        guard let listed = language.groups,
            marks.allSatisfy(listed.contains),
            groups.dropFirst().allSatisfy({ $0.count == Self.groupSize })
        else { return nil }
        return figures(groups.joined())
    }

    private func marked(_ groups: [String], marks: [String]) -> Set<Saying>? {
        guard let listed = language.marks, marks.allSatisfy({ listed[$0] != nil }) else { return nil }
        var sayings = figures(groups[0])
        for (mark, group) in zip(marks, groups.dropFirst()) {
            let forms = listed[mark] ?? []
            let after = figures(group)
            var next = Set<Saying>()
            for saying in sayings {
                for form in forms {
                    for rest in after {
                        next.insert(
                            Saying(
                                head: saying.whole + (form.isEmpty ? Self.pause : Self.plain(form)) + rest.head,
                                last: rest.last,
                                value: rest.value,
                                words: saying.words + Self.count(form) + rest.words
                            )
                        )
                    }
                }
                if forms.contains(""), group.allSatisfy({ $0 == "0" }) {
                    next.insert(saying)
                }
            }
            sayings = next
        }
        return sayings
    }

    private func figures(_ digits: String) -> Set<Saying> {
        let zeros = digits.prefix { $0 == "0" }.count
        let leading = min(zeros, digits.count - 1)
        let rest = String(digits.dropFirst(leading))
        guard let value = Int(rest), value < limit else { return [] }
        var sayings = Set(cardinal(value))
        if language.pairs == true, (Self.hundred..<Self.yearsEnd).contains(value), rest.count >= 3 {
            sayings.formUnion(pairs(rest))
        }
        for _ in 0..<leading {
            sayings = Set(sayings.flatMap { saying in
                zero.map { form in
                    Saying(
                        head: Self.plain(form) + saying.head,
                        last: saying.last,
                        value: saying.value,
                        words: Self.count(form) + saying.words
                    )
                }
            })
        }
        return sayings
    }

    private var zero: [String] { language.numbers[0] ?? [] }

    private func pairs(_ digits: String) -> [Saying] {
        let head = String(digits.dropLast(2))
        let tail = String(digits.suffix(2))
        guard let first = Int(head) else { return [] }
        let after: [Saying]
        if tail == "00" {
            after = (language.scales[Self.hundred] ?? []).map {
                Saying(head: "", last: Self.plain($0), value: Self.hundred, words: Self.count($0))
            }
        } else {
            after = Array(figures(tail))
        }
        return cardinal(first).flatMap { before in
            after.map { rest in
                Saying(
                    head: before.whole + rest.head,
                    last: rest.last,
                    value: rest.value,
                    words: before.words + rest.words
                )
            }
        }
    }

    static func plain(_ form: String) -> String {
        TranscriptAligner.fold(TranscriptAligner.normalize(form))
    }

    static func count(_ form: String) -> Int {
        form.split(separator: " ").count
    }

    static let pause = "|"
    private static let hundred = 100
    private static let thousand = 1000
    private static let yearsEnd = 10_000
    private static let groupSize = 3
}
