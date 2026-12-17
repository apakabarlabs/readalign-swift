extension Numerals {
    func decimal(_ token: String) -> String {
        guard let places = language.romanPlaces, !token.isEmpty else { return token }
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
            parts.append(words(forms, value: 0))
        }
        return .any([literal, .all(parts)])
    }
}
