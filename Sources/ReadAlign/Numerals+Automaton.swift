import Foundation

private struct Pair: Hashable {
    let mine: Int
    let theirs: Int
}

extension Numerals {
    struct Automaton: Sendable {
        private var steps: [[(scalar: Unicode.Scalar?, to: Int)]] = [[]]
        private var end = 0

        init(_ said: Said, keepingPauses: Bool) {
            end = build(said, from: 0, keepingPauses: keepingPauses)
        }

        private mutating func state() -> Int {
            steps.append([])
            return steps.count - 1
        }

        private mutating func build(_ said: Said, from start: Int, keepingPauses: Bool) -> Int {
            switch said {
            case let .word(text, _, _):
                return chain(text.unicodeScalars, from: start)
            case .pause:
                return keepingPauses ? chain(Numerals.pause.unicodeScalars, from: start) : start
            case let .all(parts):
                return parts.reduce(start) { reached, part in
                    build(part, from: reached, keepingPauses: keepingPauses)
                }
            case let .any(options):
                let joined = state()
                for option in options {
                    let reached = build(option, from: start, keepingPauses: keepingPauses)
                    steps[reached].append((nil, joined))
                }
                return joined
            }
        }

        private mutating func chain(_ scalars: String.UnicodeScalarView, from start: Int) -> Int {
            var reached = start
            for scalar in scalars {
                let next = state()
                steps[reached].append((scalar, next))
                reached = next
            }
            return reached
        }

        private func closure(_ states: Set<Int>) -> Set<Int> {
            var found = states
            var waiting = Array(states)
            while let current = waiting.popLast() {
                for step in steps[current] where step.scalar == nil && !found.contains(step.to) {
                    found.insert(step.to)
                    waiting.append(step.to)
                }
            }
            return found
        }

        func accepts(_ text: String) -> Bool {
            var states = closure([0])
            for scalar in text.unicodeScalars {
                var next = Set<Int>()
                for current in states {
                    for step in steps[current] where step.scalar == scalar { next.insert(step.to) }
                }
                guard !next.isEmpty else { return false }
                states = closure(next)
            }
            return states.contains(end)
        }

        func meets(_ other: Automaton) -> Bool {
            var seen: Set<Pair> = [Pair(mine: 0, theirs: 0)]
            var waiting = [Pair(mine: 0, theirs: 0)]
            func visit(_ pair: Pair) {
                if seen.insert(pair).inserted { waiting.append(pair) }
            }
            while let pair = waiting.popLast() {
                if pair.mine == end, pair.theirs == other.end { return true }
                for step in steps[pair.mine] {
                    if let scalar = step.scalar {
                        for theirs in other.steps[pair.theirs] where theirs.scalar == scalar {
                            visit(Pair(mine: step.to, theirs: theirs.to))
                        }
                    } else {
                        visit(Pair(mine: step.to, theirs: pair.theirs))
                    }
                }
                for theirs in other.steps[pair.theirs] where theirs.scalar == nil {
                    visit(Pair(mine: pair.mine, theirs: theirs.to))
                }
            }
            return false
        }
    }
}
