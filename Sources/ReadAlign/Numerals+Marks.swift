import Foundation

extension Numerals {
    func grouped(_ groups: [String], marks: [String]) -> Said? {
        guard let listed = language.groups,
            marks.allSatisfy(listed.contains),
            groups.dropFirst().allSatisfy({ $0.count == Self.groupSize })
        else { return nil }
        return figures(groups.joined())
    }

    func groupedThenMarked(_ groups: [String], marks: [String]) -> Said? {
        guard marks.count >= Self.pair, let last = marks.last, let listed = language.groups,
            !listed.contains(last), language.marks?[last] != nil,
            let grouped = grouped(Array(groups.dropLast()), marks: Array(marks.dropLast()))
        else { return nil }
        return marked(grouped, after: [last], groups: [groups[groups.count - 1]])
    }

    func marked(_ groups: [String], marks: [String]) -> Said? {
        guard let listed = language.marks, marks.allSatisfy({ listed[$0] != nil }),
            let first = figures(groups[0])
        else { return nil }
        return marked(first, after: marks, groups: Array(groups.dropFirst()))
    }

    private func marked(_ start: Said, after marks: [String], groups: [String]) -> Said? {
        var parts = [start]
        for (mark, group) in zip(marks, groups) {
            let forms = language.marks?[mark] ?? []
            var options: [Said] = []
            if let after = figures(group) {
                let said = forms.map {
                    $0.isEmpty ? Said.pause : .word(Self.plain($0), words: Self.count($0), value: 0)
                }
                options.append(.all([.any(said), after]))
            }
            if language.elideZeroAfter?.contains(mark) == true, group.allSatisfy({ $0 == "0" }) {
                options.append(.nothing)
            }
            guard let step = Self.either(options) else { return nil }
            parts.append(step)
        }
        return .all(parts)
    }
}
