import Foundation

/// Turning the pieces a recogniser answers in into the words it heard.
///
/// A recogniser answers in tokens, not in words: `▁be`, `aut`, `y's`. Where one word ends
/// and the next begins is the recogniser's convention, not the caller's, and every side
/// that reads the same model has to read that convention the same way — otherwise one
/// returns `beauty's` where another returns `beautys` and a third splits the word in two,
/// and the three cannot be held against each other however alike they heard the sound.
public enum Words {
    private static let opensAWord: Set<Character> = ["▁", "|", " ", "\t", "\n"]

    private static let unheard = "<unk>"

    /// The words in a recogniser's tokens, each timed from the first token it opens with
    /// to the last it closes with.
    ///
    /// Marks at either end of a word are left off: a word the model wrote `increase,` is
    /// the word `increase`, and the comma is the model's punctuation rather than anything
    /// it heard. Marks inside a word stay, because `beauty's` and `self-substantial` are
    /// words and `beautys` is not.
    public static func spoken(_ tokens: [RecognizedWord]) -> [RecognizedWord] {
        var words: [RecognizedWord] = []
        var text = ""
        var start = 0.0
        var end = 0.0

        for token in tokens {
            for character in token.text.replacingOccurrences(of: unheard, with: "") {
                if opensAWord.contains(character) {
                    if !text.isEmpty {
                        words.append(RecognizedWord(text: text, start: start, end: end))
                        text = ""
                    }
                    continue
                }
                if text.isEmpty { start = token.start }
                text.append(character)
                end = token.end
            }
        }
        if !text.isEmpty {
            words.append(RecognizedWord(text: text, start: start, end: end))
        }
        return words.compactMap(trimmed)
    }

    private static func trimmed(_ word: RecognizedWord) -> RecognizedWord? {
        var scalars: [Unicode.Scalar] = []
        var alone: [Bool] = []
        for cluster in TranscriptAligner.clusters(word.text) {
            let figure = Numerals.isFigure(cluster: cluster)
            for scalar in cluster.unicodeScalars {
                scalars.append(scalar)
                alone.append(figure)
            }
        }
        func stays(_ index: Int, beside neighbour: Int) -> Bool {
            if said.contains(scalars[index].properties.generalCategory) { return true }
            return Numerals.isSign(cluster: String(scalars[index]))
                && alone.indices.contains(neighbour)
                && alone[neighbour]
        }
        var start = 0
        var end = scalars.count
        while start < end, !stays(start, beside: start + 1) { start += 1 }
        while end > start, !stays(end - 1, beside: end - 2) { end -= 1 }
        guard start < end else { return nil }
        var text = String.UnicodeScalarView()
        text.append(contentsOf: scalars[start..<end])
        return RecognizedWord(text: String(text), start: word.start, end: word.end)
    }

    private static let said: Set<Unicode.GeneralCategory> = [
        .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
        .nonspacingMark, .spacingMark, .enclosingMark,
        .decimalNumber, .letterNumber, .otherNumber
    ]
}
