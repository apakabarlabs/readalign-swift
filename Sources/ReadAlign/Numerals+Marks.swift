import Foundation

extension Numerals {
    func grouped(_ groups: [String], marks: [String]) -> Set<Saying>? {
        guard let listed = language.groups,
            marks.allSatisfy(listed.contains),
            groups.dropFirst().allSatisfy({ $0.count == Self.groupSize })
        else { return nil }
        return figures(groups.joined())
    }

    func groupedThenMarked(_ groups: [String], marks: [String]) -> Set<Saying>? {
        guard marks.count >= Self.pair, let last = marks.last, let listed = language.groups,
            !listed.contains(last), language.marks?[last] != nil,
            let grouped = grouped(Array(groups.dropLast()), marks: Array(marks.dropLast()))
        else { return [] }
        return marked(grouped, after: [last], groups: [groups[groups.count - 1]])
    }

    func marked(_ groups: [String], marks: [String]) -> Set<Saying>? {
        guard let listed = language.marks, marks.allSatisfy({ listed[$0] != nil }) else {
            return []
        }
        return marked(figures(groups[0]), after: marks, groups: Array(groups.dropFirst()))
    }

    func marked(_ start: Set<Saying>, after marks: [String], groups: [String]) -> Set<Saying>? {
        let listed = language.marks ?? [:]
        var sayings = start
        for (mark, group) in zip(marks, groups) {
            let forms = listed[mark] ?? []
            let after = figures(group)
            var next = Set<Saying>()
            for saying in sayings {
                for form in forms {
                    for rest in after {
                        next.insert(
                            Saying(
                                head: saying.whole + (form.isEmpty ? Self.pause : Self.plain(form))
                                    + rest.head,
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
                guard next.count <= Self.mostReadings else { return nil }
            }
            sayings = next
        }
        return sayings
    }
}
