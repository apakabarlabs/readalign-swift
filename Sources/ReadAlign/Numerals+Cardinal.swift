import Foundation

extension Numerals {
    func cardinal(_ value: Int) -> [Saying] {
        if let forms = language.numbers[value] {
            return forms.map {
                Saying(head: "", last: Self.plain($0), value: value, words: Self.count($0))
            }
        }
        if let scale = language.scales.keys.filter({ $0 <= value }).max() {
            let count = value / scale
            var counted = cardinal(count)
            if count == 1 {
                counted += language.one.map {
                    Saying(head: "", last: Self.plain($0), value: 1, words: Self.count($0))
                }
            }
            let scaled = counted.flatMap { counting in
                (language.scales[scale] ?? []).map { form in
                    Saying(
                        head: counting.whole,
                        last: Self.plain(form),
                        value: scale,
                        words: counting.words + Self.count(form)
                    )
                }
            }
            return joined(scaled, part: count * scale, rest: value % scale)
        }
        guard let below = language.numbers.keys.filter({ $0 < value }).max() else { return [] }
        return joined(cardinal(below), part: below, rest: value - below)
    }

    func joined(_ before: [Saying], part: Int, rest: Int) -> [Saying] {
        guard rest > 0 else { return before }
        let joins =
            language.joins.keys.filter { $0 <= part }.max().flatMap { language.joins[$0] } ?? [""]
        let after = cardinal(rest)
        return before.flatMap { saying in
            joins.flatMap { join in
                after.map { rest in
                    Saying(
                        head: saying.whole + Self.plain(join) + rest.head,
                        last: rest.last,
                        value: rest.value,
                        words: saying.words + Self.count(join) + rest.words
                    )
                }
            }
        }
    }
}
