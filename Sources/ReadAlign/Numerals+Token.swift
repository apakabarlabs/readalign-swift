import Foundation

extension Numerals {
    enum Run: Equatable {
        case figures(groups: [String], marks: [String], sign: String?)
        case letters(String)
    }

    static func runs(of token: String) -> [Run]? {
        let characters = TranscriptAligner.clusters(token)
        var runs: [Run] = []
        var pendingSign: String?
        var letters = ""
        var index = 0

        func closeLetters() {
            let said = TranscriptAligner.normalize(letters)
            if !said.isEmpty { runs.append(.letters(said)) }
            letters = ""
        }

        func figureAt(_ index: Int) -> Bool {
            characters.indices.contains(index) && isFigure(cluster: characters[index])
        }

        while index < characters.count {
            let character = characters[index]
            if isFigure(cluster: character) {
                closeLetters()
                let (groups, marks) = figures(in: characters, from: &index)
                var sign = pendingSign
                pendingSign = nil
                if index < characters.count, isSign(cluster: characters[index]) {
                    guard sign == nil else { return nil }
                    sign = characters[index]
                    index += 1
                }
                runs.append(.figures(groups: groups, marks: marks, sign: sign))
                continue
            }
            if isSign(cluster: character), figureAt(index + 1) {
                closeLetters()
                pendingSign = character
            } else if plain(character).isEmpty {
                closeLetters()
            } else {
                letters += character
            }
            index += 1
        }
        closeLetters()
        guard runs.contains(where: { if case .figures = $0 { true } else { false } }) else {
            return nil
        }
        return runs
    }

    /// Whether this is one of the figures `0` to `9`, the only digits a number is read from.
    public static func isFigure(_ character: Character) -> Bool {
        isFigure(cluster: String(character))
    }

    /// Whether this is a sign that stays in a token beside figures: a currency sign, `%` or `‰`.
    public static func isSign(_ character: Character) -> Bool {
        isSign(cluster: String(character))
    }

    /// Whether this is a mark that stays in a token between two figures, as in `4.30`.
    public static func isPunctuation(_ character: Character) -> Bool {
        isPunctuation(cluster: String(character))
    }

    static func hasFigures(_ word: String) -> Bool {
        word.unicodeScalars.contains { ("0"..."9").contains($0) }
    }

    static func isFigure(cluster: String) -> Bool {
        guard let scalar = single(cluster) else { return false }
        return ("0"..."9").contains(scalar)
    }

    static func isSign(cluster: String) -> Bool {
        guard let scalar = single(cluster) else { return false }
        return scalar.properties.generalCategory == .currencySymbol || percentSigns.contains(scalar)
    }

    static func isPunctuation(cluster: String) -> Bool {
        guard let scalar = single(cluster) else { return false }
        return punctuation.contains(scalar.properties.generalCategory)
            && !percentSigns.contains(scalar)
    }

    private static func single(_ cluster: String) -> Unicode.Scalar? {
        cluster.unicodeScalars.count == 1 ? cluster.unicodeScalars.first : nil
    }

    private static func figures(
        in characters: [String],
        from index: inout Int
    ) -> ([String], [String]) {
        var groups = [""]
        var marks: [String] = []
        while index < characters.count {
            let current = characters[index]
            if isFigure(cluster: current) {
                groups[groups.count - 1] += current
            } else if isPunctuation(cluster: current), index + 1 < characters.count,
                isFigure(cluster: characters[index + 1])
            {
                marks.append(current)
                groups.append("")
            } else {
                break
            }
            index += 1
        }
        return (groups, marks)
    }

    static let percentSigns: Set<Unicode.Scalar> = ["%", "‰"]
    static let punctuation: Set<Unicode.GeneralCategory> = [
        .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation,
        .initialPunctuation, .finalPunctuation, .otherPunctuation
    ]
}
