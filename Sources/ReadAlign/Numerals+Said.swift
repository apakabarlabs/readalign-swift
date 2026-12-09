import Foundation

extension Numerals {
    indirect enum Said: Sendable {
        case word(String, words: Int, value: Int)
        case pause
        case all([Said])
        case any([Said])
        case ordinal(Said, Ordinal)

        static let nothing = Said.all([])

        var canBeNothing: Bool {
            switch self {
            case let .word(text, _, _): text.isEmpty
            case .pause: false
            case let .all(parts): parts.allSatisfy(\.canBeNothing)
            case let .any(options): options.contains(where: \.canBeNothing)
            case .ordinal: false
            }
        }

        var ordinalLongest: Int? {
            switch self {
            case let .word(text, words, _): text.isEmpty ? nil : words
            case .pause, .ordinal: nil
            case let .any(options): options.compactMap(\.ordinalLongest).max()
            case let .all(parts):
                zip(parts.indices, Self.ending(parts)).reduce(into: (best: Int?.none, before: 0)) {
                    found,
                    entry in
                    let part = parts[entry.0]
                    if entry.1, let made = part.ordinalLongest {
                        found.best = max(found.best ?? 0, found.before + made)
                    }
                    found.before += part.longest
                }.best
            }
        }

        static func ending(_ parts: [Said]) -> [Bool] {
            var after = true
            var found = Array(repeating: false, count: parts.count)
            for index in parts.indices.reversed() {
                found[index] = after
                after = after && parts[index].canBeNothing
            }
            return found
        }

        var longest: Int {
            switch self {
            case let .word(_, words, _): words
            case .pause: 0
            case let .all(parts): parts.map(\.longest).reduce(0, +)
            case let .any(options): options.map(\.longest).max() ?? 0
            case let .ordinal(said, _): said.ordinalLongest ?? 0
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
        said.ordinalLongest == nil ? nil : .ordinal(said, ordinal)
    }
}
