import Foundation

extension TranscriptAligner {
    static func letters(_ word: String) -> [String] {
        clusters(lowercased(word.precomposedStringWithCanonicalMapping)).filter(isLetter)
    }

    static func clusters(_ word: String) -> [String] {
        var found: [String] = []
        var letter = String.UnicodeScalarView()
        for scalar in word.unicodeScalars {
            if let last = letter.last, !joinsOn(scalar, after: last) {
                found.append(String(letter))
                letter = String.UnicodeScalarView()
            }
            letter.append(scalar)
        }
        if !letter.isEmpty { found.append(String(letter)) }
        return found
    }

    static func joinsOn(_ scalar: Unicode.Scalar, after last: Unicode.Scalar) -> Bool {
        if isMark(scalar) || scalar == zeroWidthNonJoiner || scalar == zeroWidthJoiner {
            return true
        }
        return Rules.shared.joins(last) && scalar.properties.isAlphabetic
    }

    static func isMark(_ scalar: Unicode.Scalar) -> Bool {
        [.nonspacingMark, .enclosingMark, .spacingMark].contains(scalar.properties.generalCategory)
    }

    static let zeroWidthNonJoiner: Unicode.Scalar = "\u{200C}"
    static let zeroWidthJoiner: Unicode.Scalar = "\u{200D}"

    static func lowercased(_ word: String) -> String {
        let characters = Array(word)
        func isCased(_ index: Int) -> Bool {
            guard characters.indices.contains(index) else { return false }
            return characters[index].unicodeScalars.contains(where: \.properties.isCased)
        }
        return characters.indices
            .map { index -> String in
                guard characters[index] == "\u{03A3}" else { return characters[index].lowercased() }
                return isCased(index - 1) && !isCased(index + 1) ? "\u{03C2}" : "\u{03C3}"
            }
            .joined()
    }

    public static func normalize(_ word: String) -> String {
        let found = clusters(lowercased(word.precomposedStringWithCanonicalMapping))
        func isFigure(_ index: Int) -> Bool {
            found.indices.contains(index) && found[index].count == 1
                && Numerals.isFigure(Character(found[index]))
        }
        func isSign(_ index: Int) -> Bool {
            found[index].count == 1 && Numerals.isSign(Character(found[index]))
                && (isFigure(index - 1) || isFigure(index + 1))
        }
        return found.indices
            .filter { index in
                isLetter(found[index]) || isFigure(index) || isSign(index)
                    || (isFigure(index - 1) && isFigure(index + 1) && found[index].count == 1
                        && Numerals.isPunctuation(Character(found[index])))
            }
            .map { found[$0] }
            .joined()
    }

    static func isLetter(_ cluster: String) -> Bool {
        guard let category = cluster.unicodeScalars.first?.properties.generalCategory else {
            return false
        }
        return [
            .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
            .letterNumber
        ].contains(category)
    }

    public static func fold(_ word: String) -> String {
        let scalars = word.decomposedStringWithCanonicalMapping.unicodeScalars
            .filter { !Rules.shared.lifts($0) }
        let lifted = String(String.UnicodeScalarView(scalars)).precomposedStringWithCanonicalMapping
        return
            lifted
            .map { character in Rules.shared.foldedLetters[String(character)] ?? String(character) }
            .joined()
    }
}
