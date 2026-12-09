import Foundation

extension Numerals {
    indirect enum Said: Sendable {
        case word(String, words: Int, value: Int)
        case pause
        case all([Said])
        case any([Said])

        static let nothing = Said.all([])

        var canBeNothing: Bool {
            switch self {
            case let .word(text, _, _): text.isEmpty
            case .pause: false
            case let .all(parts): parts.allSatisfy(\.canBeNothing)
            case let .any(options): options.contains(where: \.canBeNothing)
            }
        }

        var longest: Int {
            switch self {
            case let .word(_, words, _): words
            case .pause: 0
            case let .all(parts): parts.map(\.longest).reduce(0, +)
            case let .any(options): options.map(\.longest).max() ?? 0
            }
        }
    }

    static func either(_ options: [Said]) -> Said? {
        options.isEmpty ? nil : options.count == 1 ? options[0] : .any(options)
    }

    func words(_ forms: [String], value: Int) -> Said {
        .any(forms.map { .word(Self.plain($0), words: Self.count($0), value: value) })
    }

    func ordinal(_ said: Said, _ ordinal: Ordinal) -> Said? {
        switch said {
        case let .word(text, words, value):
            guard !text.isEmpty else { return nil }
            let stems = ordinal.stems?[value].map { $0.map(Self.plain) } ?? [text]
            return .any(
                stems.flatMap { stem in
                    ordinal.endings.map { .word(stem + Self.plain($0), words: words, value: value) }
                }
            )
        case .pause:
            return nil
        case let .any(options):
            return Self.either(options.compactMap { self.ordinal($0, ordinal) })
        case let .all(parts):
            guard let last = parts.last else { return nil }
            let before = Array(parts.dropLast())
            var options: [Said] = []
            if let made = self.ordinal(last, ordinal) {
                options.append(.all(before + [made]))
            }
            if last.canBeNothing, let made = self.ordinal(.all(before), ordinal) {
                options.append(made)
            }
            return Self.either(options)
        }
    }
}
