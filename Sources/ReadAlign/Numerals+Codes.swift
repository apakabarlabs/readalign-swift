extension Numerals {
    func decimal(_ token: String) -> String {
        guard let places = language.romanPlaces, token.count >= (language.romanMinLength ?? 1)
        else { return token }
        var rest = token[...]
        var value = 0
        for place in places {
            guard let digit = place.lastIndex(where: { rest.hasPrefix($0) }) else { return token }
            value = value * 10 + digit
            rest = rest.dropFirst(place[digit].count)
        }
        return rest.isEmpty && value > 0 ? String(value) : token
    }

    func codeLetters(_ letters: String, literal: Said) -> Said {
        guard let names = language.letterNames else { return literal }
        var parts: [Said] = []
        for letter in letters {
            guard let forms = names[String(letter)] else { return literal }
            let spoken = forms.map {
                Said.word(
                    language.readingForm(TranscriptAligner.normalize($0)),
                    words: Self.count($0),
                    value: 0
                )
            }
            parts.append(.any(spoken))
        }
        return .any([literal, .all(parts)])
    }
}

extension Numerals.Language {
    func readingForm(_ normalized: String) -> String {
        guard let preserveLetters else { return TranscriptAligner.fold(normalized) }
        return normalized.map {
            let letter = String($0)
            return preserveLetters.contains(letter) ? letter : TranscriptAligner.fold(letter)
        }.joined()
    }
}
