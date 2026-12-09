import Foundation

extension Numerals {
    enum Run: Equatable {
        case figures(groups: [String], marks: [String], sign: String?)
        case letters(String)
    }

    static func runs(of token: String) -> [Run]? {
        let characters = Array(token)
        var runs: [Run] = []
        var pendingSign: String?
        var letters = ""
        var index = 0

        func closeLetters() {
            let said = plain(letters)
            if !said.isEmpty { runs.append(.letters(said)) }
            letters = ""
        }

        while index < characters.count {
            let character = characters[index]
            if isFigure(character) {
                closeLetters()
                let (groups, marks) = figures(in: characters, from: &index)
                var sign = pendingSign
                pendingSign = nil
                if index < characters.count, isSign(characters[index]) {
                    guard sign == nil else { return nil }
                    sign = String(characters[index])
                    index += 1
                }
                runs.append(.figures(groups: groups, marks: marks, sign: sign))
                continue
            }
            if isSign(character), index + 1 < characters.count, isFigure(characters[index + 1]) {
                closeLetters()
                pendingSign = String(character)
            } else if plain(String(character)).isEmpty {
                closeLetters()
            } else {
                letters.append(character)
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
        character.isASCII && character.isNumber
    }

    static func hasFigures(_ word: String) -> Bool {
        word.contains(where: isFigure)
    }

    /// Whether this is a sign that stays in a token beside figures: a currency sign, `%` or `‰`.
    public static func isSign(_ character: Character) -> Bool {
        character.unicodeScalars.count == 1
            && (character.unicodeScalars.first?.properties.generalCategory == .currencySymbol
                || percentSigns.contains(character))
    }

    /// Whether this is a mark that stays in a token between two figures, as in `4.30`.
    public static func isPunctuation(_ character: Character) -> Bool {
        guard character.unicodeScalars.count == 1, let scalar = character.unicodeScalars.first
        else {
            return false
        }
        return punctuation.contains(scalar.properties.generalCategory)
            && !percentSigns.contains(character)
    }

    private static func figures(
        in characters: [Character],
        from index: inout Int
    ) -> ([String], [String]) {
        var groups = [""]
        var marks: [String] = []
        while index < characters.count {
            let current = characters[index]
            if isFigure(current) {
                groups[groups.count - 1].append(current)
            } else if isPunctuation(current), index + 1 < characters.count,
                isFigure(characters[index + 1])
            {
                marks.append(String(current))
                groups.append("")
            } else {
                break
            }
            index += 1
        }
        return (groups, marks)
    }

    static let percentSigns: Set<Character> = ["%", "‰"]
    static let punctuation: Set<Unicode.GeneralCategory> = [
        .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation,
        .initialPunctuation, .finalPunctuation, .otherPunctuation
    ]
}
