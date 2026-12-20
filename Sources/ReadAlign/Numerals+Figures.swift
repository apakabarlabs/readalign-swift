import Foundation

extension Numerals {
    /// Replaces the longest recognized number at each word boundary, preserving punctuation.
    public func figures(in text: String) -> String {
        func isWordCharacter(_ character: Character) -> Bool {
            TranscriptAligner.isLetter(String(character)) || character.isNumber
        }
        let tokens = text.split { !isWordCharacter($0) && !"-'’".contains($0) }
            .compactMap { token -> Range<String.Index>? in
                guard let first = token.firstIndex(where: isWordCharacter),
                    let last = token.lastIndex(where: isWordCharacter)
                else { return nil }
                return first..<text.index(after: last)
            }
        var output = ""
        var cursor = text.startIndex
        var index = 0
        while index < tokens.count {
            defer { index += 1 }
            let token = text[tokens[index]]
            let head: (last: Int, figures: String)? =
                token.allSatisfy(\.isNumber)
                ? (index, String(token)) : number(in: text, tokens: tokens[index...])
            guard var found = head else { continue }
            if let fraction = fraction(in: text, tokens: tokens, after: found.last) {
                found = (fraction.last, found.figures + fraction.figures)
            }
            if let end = percent(in: text, tokens: tokens, after: found.last) {
                found = (end, found.figures + "%")
            }
            if found.figures == "1", found.last == index { continue }
            output += text[cursor..<tokens[index].lowerBound]
            index = found.last
            cursor = tokens[index].upperBound
            output += found.figures
            if found.figures.hasSuffix("."), text[cursor...].first == "." {
                cursor = text.index(after: cursor)
            }
        }
        return output + text[cursor...]
    }

    private func fraction(
        in text: String,
        tokens: [Range<String.Index>],
        after index: Int
    ) -> (last: Int, figures: String)? {
        guard index + 2 < tokens.count,
            let mark = language.marks?.first(where: {
                $0.value.contains(text[tokens[index + 1]].lowercased())
            })?.key,
            text[tokens[index].upperBound..<tokens[index + 1].lowerBound] == " ",
            text[tokens[index + 1].upperBound..<tokens[index + 2].lowerBound] == " ",
            let tail = number(in: text, tokens: tokens[(index + 2)...]),
            tail.figures.allSatisfy(\.isNumber)
        else { return nil }
        return (tail.last, mark + tail.figures)
    }

    private func percent(in text: String, tokens: [Range<String.Index>], after index: Int) -> Int? {
        for form in language.signs?["%"] ?? [] {
            let end = index + Self.count(form)
            if end < tokens.count,
                text[tokens[index].upperBound..<tokens[end].upperBound].lowercased() == " " + form
            {
                return end
            }
        }
        return nil
    }

    private func isWord(
        _ token: String,
        in text: String,
        tokens: ArraySlice<Range<String.Index>>,
        index: Int
    ) -> Bool {
        guard !token.contains(where: \.isNumber) else { return false }
        if index == tokens.startIndex { return true }
        let gap = text[tokens[index - 1].upperBound..<tokens[index].lowerBound]
        return gap.allSatisfy { $0.isWhitespace && !$0.isNewline }
    }

    private func number(
        in text: String,
        tokens: ArraySlice<Range<String.Index>>
    )
        -> (last: Int, figures: String)?
    {
        let start = tokens[tokens.startIndex].lowerBound
        var best: (Int, String)?
        var sum = Sum()
        var lead: Int?
        var joining = false
        for (index, range) in zip(tokens.indices, tokens) {
            let token = String(text[range])
            guard isWord(token, in: text, tokens: tokens, index: index) else { break }
            if index == tokens.startIndex, language.one.contains(token.lowercased()) { continue }
            let options = values(token)
            guard options.count == 1, let value = options.first else {
                if !joining, lead != nil,
                    language.joins.values.contains(where: { $0.contains(token.lowercased()) })
                {
                    joining = true
                    continue
                }
                break
            }
            joining = false
            let spelled = String(text[start..<range.upperBound])
            guard sum.add(value, scale: language.scales[value] != nil) else { break }
            guard let digits = rendered(sum.total + sum.group, lead: lead, as: spelled) else {
                if value == 0, index == tokens.startIndex + 1, language.pairs == true { continue }
                break
            }
            lead = lead ?? value
            best = (index, digits.text)
        }
        return best
    }

    private func rendered(_ sum: Int, lead: Int?, as words: String) -> (value: Int, text: String)? {
        if let direct = render(sum, as: words) { return direct }
        guard language.pairs == true, let lead, lead < Self.hundred, sum - lead < Self.hundred
        else { return nil }
        return render(lead * Self.hundred + (sum - lead), as: words)
    }

    private struct Sum {
        var total = 0
        var group = 0

        mutating func add(_ value: Int, scale: Bool) -> Bool {
            if scale {
                if value == Numerals.thousand {
                    if total > 0 { return false }
                    total = max(group, 1) * value
                    group = 0
                } else {
                    if group >= value { return false }
                    group = max(group, 1) * value
                }
            } else {
                group += value
            }
            return true
        }
    }

    private func render(_ value: Int, as words: String) -> (value: Int, text: String)? {
        let digits = String(value)
        guard value < limit, let cardinal = figures(digits) else { return nil }
        let text = language.readingForm(TranscriptAligner.normalize(words))
        if Automaton(cardinal, keepingPauses: false).accepts(text) {
            return (value, digits)
        }
        guard let rule = language.ordinal, let ordered = ordinal(cardinal, rule),
            Automaton(ordered, keepingPauses: false).accepts(text)
        else { return nil }
        if rule.marks.contains("") { return (value, digits + ".") }
        let suffix: String
        switch (value % Self.hundred, value % 10) {
        case (11...13, _): suffix = "th"
        case (_, 1): suffix = "st"
        case (_, 2): suffix = "nd"
        case (_, 3): suffix = "rd"
        default: suffix = "th"
        }
        guard rule.marks.contains(suffix) else { return nil }
        return (value, digits + suffix)
    }
}
