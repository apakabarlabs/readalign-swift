import Foundation

extension Numerals {
    func cardinal(_ value: Int) -> Said? {
        if let forms = language.numbers[value] {
            return words(forms, value: value)
        }
        if let scale = language.scales.keys.filter({ $0 <= value }).max() {
            let count = value / scale
            var counted = cardinal(count).map { [$0] } ?? []
            if count == 1 {
                counted.append(words(language.one, value: 1))
            }
            guard let counting = Self.either(counted) else { return nil }
            let scaled = Said.all([counting, words(language.scales[scale] ?? [], value: scale)])
            return joined(scaled, part: count * scale, rest: value % scale)
        }
        let tens = value / 10 * 10
        let base = language.numbers[tens] != nil && tens > 0 ? tens : nil
        guard let below = base ?? language.numbers.keys.filter({ $0 < value }).max(),
            let before = cardinal(below)
        else { return nil }
        return joined(before, part: below, rest: value - below)
    }

    func joined(_ before: Said, part: Int, rest: Int) -> Said? {
        guard rest > 0 else { return before }
        let joins =
            language.joins.keys.filter { $0 <= part }.max().flatMap { language.joins[$0] } ?? [""]
        guard let after = cardinal(rest) else { return nil }
        return .all([before, words(joins, value: 0), after])
    }
}
