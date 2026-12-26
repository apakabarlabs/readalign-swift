# readalign-swift

[![Tests](https://github.com/apakabarlabs/readalign-swift/actions/workflows/tests.yml/badge.svg)](https://github.com/apakabarlabs/readalign-swift/actions/workflows/tests.yml)
[![Documentation](https://github.com/apakabarlabs/readalign-swift/actions/workflows/documentation.yml/badge.svg)](https://apakabarlabs.github.io/readalign-swift/documentation/readalign/)

Lines a speech recogniser's output up against the text that was read, and says when each word of that text was spoken.

This is not transcription. The words are known in advance; the recogniser is only asked where they are, and it will get some of them wrong, the more so the further the text is from what it was trained on. So words are matched by how alike they look on paper rather than by equality, and a word left unmatched has its time interpolated from the words around it.

## What it handles

- **A misheard word.** `stowage` comes back as `stoage`, `harbour` as `harbor`. Matched on similarity, so the word keeps its own time.
- **A word the recogniser wrote without its diacritics.** `čaša` comes back as `casa`, `łódź` as `lodz`. Likeness is measured with the marks lifted, or a short word in a language that uses them would not be found at all.
- **A word boundary in the wrong place.** `shouldst owe` comes back as `should stow`: the same sound, the gap moved one consonant cluster. Matched as a pair, on a stricter bar than a single word.
- **One written word heard as several.** A hyphenated compound says how many parts it has, and the whole of what was heard is timed across all of them.
- **Several written words heard as one.** `every where` comes back as `everywhere`; the stretch is shared out between them by speech weight rather than given to both.
- **A word nobody said.** A gap costs less than a bad pair, so a false start or an `um` is passed over instead of being pushed into a neighbouring word.
- **A run of words the recogniser dropped.** Their time is shared across the gap they left, by speech weight, so a long word does not get the same slice of a pause as `a`. If the gap is nothing at all, room comes from the neighbour that swallowed them.

## Use

```swift
import ReadAlign

let spans = TranscriptAligner.align(
    expected: ["From", "fairest", "creatures", "we", "desire", "increase"],
    heard: [
        RecognizedWord(text: "from", start: 0.00, end: 0.32),
        RecognizedWord(text: "farest", start: 0.32, end: 0.81),
        RecognizedWord(text: "creatures", start: 0.81, end: 1.44),
        RecognizedWord(text: "we", start: 1.44, end: 1.60),
        RecognizedWord(text: "desire", start: 1.60, end: 2.08),
        RecognizedWord(text: "increase", start: 2.08, end: 2.72)
    ],
    duration: 3.0
)
// spans[1] == WordSpan(start: 0.32, end: 0.81)
```

One span per expected word, in reading order. What a word is on the page — which line it sits in, which of its letters get painted — stays with the caller.

The one exception is a recording nothing was heard in: that comes back empty rather than with a span per word, because every span would be a guess dressed as a measurement. Check for it before indexing.

Words go in **as they are printed**, hyphens and elision marks and all. `pair` normalises them itself, and it counts the parts of a hyphenated compound before it does; handing it words already stripped of their hyphens tells it every word prints as one, and a compound heard as three words can then never be matched at all.

To ask only which word came back as which, without times:

```swift
let matches = TranscriptAligner.pair(
    expected: ["hearts", "shouldst", "owe"],
    heard: ["hearts", "should", "stow"],
    threshold: 0.6
)
// the pair whose boundary moved comes back as one match: expected 1..<3, heard 1..<3
```

### Recogniser patches

`pair` and `align` both take an optional `equivalent` closure, asked as `(written, heard, the written word before it)`. It is for pairs a particular recogniser reliably gets wrong in a way similarity cannot carry: `heir` and `air` share two letters and would never be offered for comparison otherwise, so the patch that knows better is never asked unless the patch reaches the alignment itself. Homophones are why `align` takes it too: read aloud, `queue` comes back written `cue`, and a reading refused over that is a good recording thrown away.

The predecessor comes along because such a patch is often confined to one turn of phrase, and only the alignment knows what stands where.

It is asked with either side joined up as well, because a recogniser writes a hyphenated compound as two words and two written words as one, and both are one entry in a patch table. Without the joined-written question a model that runs two words together is unpatchable: `in sense` comes back `incense`, which is what those two words sound like said in a row, and similarity alone will not carry it over the join bar. Narrowing the patch entry to the second word instead does not work, since the one heard word is then spent on it and the first has nothing left to match.

### Holding a word open through the silence after it

One of the three calls that need the recording. A recogniser marks where a word stops being audible, not where the voice has finished with it, so a passage played to the mark stops a hair short of itself. Give `SilenceHold.held` the samples and the marks come back carried into the quiet, and never into the word that follows.

### Cutting one word out with the quiet around it

The second. A recogniser also marks a word from where it is sure of it, which is past the consonant the word opens with: the burst of a `c` or a `ch` is quieter than the voice and comes before the vowel. Cut at the marks, `crime` is heard as `prime` and `cheat` as `sheet`. `SilenceHold.widened` moves each start back through the quiet before the word and each end on through the quiet after it, stopping where the recording speaks again. Neither edge passes the middle of the gap to the neighbouring mark, the ends of the recording, or `hold_limit` from its own mark, and an edge with no quiet before any of those stays where it was. So does an edge that would move by less than `least_widening`: a few milliseconds change nothing a listener hears, but they change what a recogniser answers about the cut. Two words marked edge to edge share that edge, and where it falls inside a sound it goes first to the middle of the nearest pause within `hold_limit`: read as a list in one breath, the next word's opening `s` or `f` sounds before its mark, and a cut at the mark ends the earlier word on it. The edge goes no further than the middle of either word, so a short word keeps the pause after it. An edge two words share that lies in a pause, or within `least_widening` of one, goes to the middle of that pause too, however long the pause, unless the middle is closer than `least_widening`; so do two marks with a gap inside one pause: left at the edge of the pause, a cut plays the first of the next word's sound with the word before it, or takes it from the word it opens.

```swift
let spans = TranscriptAligner.align(expected: words, heard: heard, duration: duration)
let cuts = SilenceHold.widened(spans, samples: samples, sampleRate: 16_000)
```

### Hearing one recording in several framings

What a recogniser answers for one and the same speech turns on the silence around it, and a speaker starts and stops a recording wherever they please. `Framing.all` lists every lead silence of `framings.yaml` with every tail silence of it, leads first, and `framed` puts one of them around the samples, each side counted to the nearest whole sample; `silence(at:)` gives those two counts to a caller that keeps its samples in a buffer of its own. Hearing a recording in all of them, and reading what it was heard as over all of them, answers for the speech rather than for one framing of it.

```swift
let answers = Framing.all.map { framing in
    recognise(framing.framed(samples, sampleRate: 16_000))
}
```

### Reading what a recogniser answered

A recogniser answers in tokens, not in words: `▁be`, `aut`, `y's`. `Words.spoken` gathers them into words, timed from the token each opens with to the one it closes with. A token opening with `▁`, a space or `|` opens a word; marks at either end of a word are the model's punctuation and are left off, while marks inside it stay, because `beauty's` and `self-substantial` are words and `beautys` is not. What is left off at an end is every code point that is not a letter, a combining mark or a number (Unicode `L`, `M`, `N`), so an accent stays on its letter and a joiner goes; a sign stays only beside a figure standing as a character of its own, so `$1́` is `1́`.

Here rather than in each caller, because where one word ends is the model's convention. Written out by each side, one returns `beauty's` where another returns `beautys` and a third splits the word in two, and the three readings cannot be held against each other however alike they heard the sound.

### Cutting a recording into pieces

The third. A recogniser given a long reading cuts it into windows of its own, and every runtime cuts differently: a forty-second reading handed whole to one and in fifteen-second windows to another is two different questions, and the answers cannot be held against each other. `Pieces.cuts` returns the ranges to ask in, cut at the pauses `Pieces.pauses` finds and overlapping so that no word falls on a seam. Where no pause offers itself the piece ends on length alone. A seam that would then share no audio gets `edge_overlap` seconds of common ground, so the join can remove boundary duplicates. This is not the floor measured and removed in 0.12.0: that floor moved every overlap shorter than itself, 223 of 631 seams over 154 readings. The current rule moves only the 57 seams that would otherwise have no overlap.

A pause is found against the threshold the recording sets for itself: quiet is what does not stand well above its quietest tenth. Nothing quieter than `quiet_below_voice` of the voice is ever speech, so the stretches of exact zero a synthesised voice leaves cannot make the hiss of its pauses pass for speech. A reading with hardly any silence in it therefore offers no pause at all and is cut on length, because there nothing stands out from that tenth.

`Pieces.joined` takes what each piece came back with, in the seconds of that piece, and gives back the reading in the seconds of the whole recording. The overlap means a word at a seam arrives twice, and the second copy goes by the text: the longest run the two pieces say alike inside the overlap is found, and everything the coming piece says up to the end of it comes off. A piece the recogniser had nothing to say about adds nothing, which is an answer rather than a fault. A transcript missing for a piece is refused: every word after it would otherwise be placed at the wrong moment, and the reading would come back looking whole.

By the text and not by the clock, because the clock is the one thing two builds of one model do not share. Measured on a sonnet, the same word came back 0.20 s apart in two pieces of one recording, and a different runtime marks it somewhere else again: a rule that asks how close two marks are then keeps the word twice on one build and once on another, from the same recording and the same cut. Searching only inside the overlap is what keeps a word the reading genuinely says twice from being taken for a second copy.

The run is looked for anywhere inside the overlap rather than at its edges, because a recogniser drops or invents a word at the edge of what it was given: one piece ended `...by time decease we` where the other heard no `we` at all, and a run pinned to the edges would have found nothing and left the whole overlap said twice. A run of a single word counts only when it is the whole of what the coming piece says in the overlap, or a word as common as `the` would pair with itself by chance.

Past the run the coming piece is believed and the piece before it is not. They cover the same seconds there, and the one that goes on past them heard them with what follows, while the other was hearing the last of what it was given — which is where a recogniser invents. So `we` above does not reach the reading at all.

### When the recogniser answers nothing or stops early

Parakeet answers some pieces of ordinary speech with no words at all. Whether it does turns on where the piece starts and how long it is together rather than on the speech in it: the mel statistics are taken over the piece, so its length moves them, and past some edge the decoder predicts blank at every frame. Handing over a little less of the tail moves the piece off that edge.

`Pieces.heard` calls the recogniser for you and asks again while nothing comes back, taking `ask_again_trims` off the tail in turn and keeping the first answer with words in it. Measured over ten sonnets it gave back every silent piece. A piece shorter than `shortest_worth_asking_again` is asked once: nothing here tells speech from silence, so a piece that is genuinely quiet would otherwise pay for the whole list before answering nothing. What comes back is missing whatever was said in the trimmed tail, which the overlap with the next piece covers.

A non-empty answer can stop just as completely halfway through its audio. When silence follows the last returned word and speech then resumes, `Pieces.heard` asks the tail again with `partial_answer_overlap` seconds of already recognised context. The shared words join the answers; without that agreement the retry is discarded rather than duplicating the transcript.

### Other languages

Time is shared out among unmatched words by `SpeechWeighting`. A protocol rather than a function so each language brings its own: syllable counting by vowel groups holds for English and breaks on languages that write vowels differently or not at all.

`EnglishSyllableWeighting` counts vowel groups less a silent final `e`, not dropped after `l`. It is wrong on plenty of words (`fire`, `buried`), which is affordable while it only decides whether `self-substantial` gets four times the airtime of `I`. `EvenWeighting` counts every word as one, for a language whose syllables this package cannot count. Pass your own for anything else — but note that what comes back from it is not trusted: a weight that is not a finite number is read as one, because a comparison against such a value is false whichever way round it is put and it would otherwise travel through into every span.

## How it works

### The alignment

Needleman-Wunsch over the two sequences. Both are in reading order, so the alignment may skip words on either side but never reorder them.

Aligning the whole utterance at once, rather than walking forward and stopping at the first divergence, is what lets a caller be told which words went wrong rather than only where things first went wrong: a word mangled in the middle of a line no longer hides the correct words after it.

Every cell of the table is the best of six moves: the two words straight against each other, a skip on either side, one written word against a run of heard words joined up, two written words against one heard word joined up, and both sides joined at once.

### What each move is worth

| move | worth |
|---|---|
| a straight pair at or above the bar | its similarity, `0.6`–`1.0` |
| a joined pair at or above the join bar | its similarity, `0.9`–`1.0` |
| anything below its bar | `-1.5` |
| skipping one word, either side | `-0.5` |

Two words that are merely not opposites still share letters, so raw similarity would pair anything with anything rather than leave a word unpaired. Below the bar a pairing has to be worth **less than passing both words over**, which is what puts a false start outside the line instead of on top of its first words. That is the whole job of the `-1.5`: it is not a measurement, only a number low enough that two skips at `-0.5` beat it.

Note that the bar is applied twice, and the second time is what decides the answer. The table uses these numbers to pick a path; the walk back then records a match only where the pair actually clears its bar. A path may run diagonally through a pair too unalike to be a match, and nothing is recorded there — which is why the exact size of the mismatch price is invisible in the result, and only its being worse than two skips matters.

### Why the join bar is stricter

Word boundaries are not agreed on: a recogniser hears `self-substantial` as two words and `whatever` as one, and neither is a mistake by the reader. So a word may also be matched against the words next to it on the other side, joined up — but only on a near-exact match.

Loosely, joining swallows the neighbouring word whole: `creatures we` would pass as `creatures`, and a swallowed word is one the reader never has to say. Hence `max(threshold, 0.9)` rather than the ordinary bar.

How many heard words one written word may be spread over comes from print: `swift-footed` is two parts, `world-without-end` three. Anything else may still take a pair, since a recogniser splits a long word wherever it likes.

The other way round, a recogniser may hear every word and write several with no space between: `a nurse at` comes back `anurseat`, and a line said at speed can come back one word. Such a word joins as many written words as its letters hold, but only when the letters are exactly theirs: nothing is missing from it, so no neighbour is swallowed. A heard word that is merely close to the joined words joins at most two of them.

### Numbers

Use `figures(in:)` for a second spelling of the same phrase.
It rewrites “one day in two thousand and eighteen” as “one day in 2018”.
A standalone cardinal one stays unchanged because it can also be an article or pronoun.

Use `values` to get the integer readings of a single token before comparing similar spellings.
For words this covers 0 through 99 and the numbers and scales listed in the language table.
For figures, `14%` gives 14 and a decimal fraction gives an empty set.
For English it recognizes `fourteen`, `twenty-third`, `14` and `14%`.
A code such as `B2` is excluded even with letter readings enabled.
Use `agree` to compare the actual readings of two tokens.

A recogniser writes most numbers it hears in figures, and a text prints them either way: `I am thirty-four` comes back `I am 34`, `two thousand and thirteen` comes back `2013`, and `из деведесетих` comes back `is 90.`. Given a language, a token with figures in it matches the words that say it, on either side, whether one word (`thirty-four`) or a run of them (`cincuenta y cuatro`, `dve hiljade šesnaeste`):

```swift
let numerals = Numerals(language: "spa")
TranscriptAligner.pair(expected: written, heard: heard, threshold: 0.6, numerals: numerals)
numerals?.reads("54", as: "cincuenta y cuatro")  // true
```

`align` takes the same argument. A language that is not in `numbers.yaml` has no `Numerals`, and its figures match only the same figures; a caller that needs every one of its languages covered asks for each and refuses the one that comes back empty.

#### What a token with figures is

Figures are `0` to `9`, each a character of its own: a figure carrying a combining mark (`1́`, the keycap `1️⃣`) is not one. Other digits are neither figures nor letters here, and normalise to nothing, as they always have. A token is cut into characters by the rule every word is compared by (see "Comparing two words"), the same in every port. Which characters are punctuation or signs follows the Unicode data of the platform a port runs on, so a character given its category after Unicode 10 may be read differently by two ports.

Which characters belong to a token is the same for every language, so a tokenizer cuts the same tokens without being told one:

- figures are word characters wherever they stand, beside letters or a hyphen as any letter would be: `21st`, `12-hour`, `B2`, `COVID-19`;
- one punctuation character (Unicode general category `P`, any of its kinds, other than `%` and `‰`) between two figures stays inside the token: `4.30`, `3.000`, `9,8`, `24/7`, `1'000`;
- a currency sign (Unicode `Sc`), `%` or `‰` touching figures stays inside the token: `$12`, `500€`, `10%`.

`Words.spoken`, `normalize` and readaloudkit's `WordTokenizer` all keep these, so `$12`, `12€` and `12` are three different words. A hyphen or minus before figures is not between two figures and does not stay: `-5` is the token `5`.

Which of those a language says, and how, is its own. A mark it does not list in `marks` or `groups`, or a sign it does not list in `signs`, leaves the token with no reading: `24/7` and `10-14` in English match only the same figures. Letters in a token are cut into words at every character that is neither a letter nor a figure. The first word after the figures and the sign beside them, if it is one of its ordinal marks (`st` in `21st`, `21-st` and `21st-century`), makes the number an ordinal and is not said; any other words are said as written, so `12-hour` reads `twelve hour` and `B2` reads `b two`. A sign is said after the number wherever it stands.

#### What a language gives

| key | what it holds | example |
|---|---|---|
| `numbers` | every number said in a word of its own, with each way of saying it | `21: [veintiuno, veintiún, veintiuna]` |
| `scales` | each number counted in front of it, with each way of saying it | `1000: [thousand]`: `two thousand` |
| `one` | what a count of one before a scale may be said as, besides the number one | `["", a]`: `thousand`, `a thousand`, `one thousand` |
| `joins` | what may be said after a part at least this large, before the rest | `10: [y]`: `treinta y uno` |
| `pairs` | that three or four figures may be said as two numbers; needs a scale of 100 | `nineteen ninety-nine`, `four thirty` |
| `marks` | each way a mark between figures is said | `",": [zarez]`: `9,8` is `devet zarez osam` |
| `elideZeroAfter` | marks after which an all-zero group may go unsaid | `[ ".", ":" ]`: `4:00` can be `four` |
| `groups` | the marks that group thousands | `3.000` is `tres mil` |
| `ordinal` | `stems`: by number, what its word becomes before an ordinal ending, where that is not the word itself; `endings`; `marks`: what is written after the figures of an ordinal, `""` for nothing | `1: [fir]`, `st`: `first` |
| `signs` | each way a sign is said | `"$": [dollars, dollar]` |

#### How a number is said

One rule for every language, giving every way of saying a number:

1. A number listed in `numbers` is said in any of its forms, and in no other way.
2. Otherwise, if it reaches a scale, take the largest scale it reaches. Say the count of that scale, then the scale, then, if anything is left, a join and the rest. A count of one is said as any form of one or of `one`. `2013` is `two thousand and thirteen`, `1996` is `mil novecientos noventa y seis`.
3. Otherwise, round down to the nearest ten. If that number is missing, take the largest listed number below the original one. Say that number, a join, and the rest. Polish `26` uses `20` and `6` even though `21` has its own entry.
4. Where a language has `pairs`, a number of three or four figures may also be said as the figures before the last two, then the last two. The last two are said as the scale of 100 when they are both zero, and otherwise as a number: `nineteen hundred`, `nineteen oh five`, `twenty eleven`.

The join after a part is the one listed for the largest key no larger than the part; with no such key, nothing is said there. A number from a thousand of the largest scale upwards has no reading.

Before any of that, figures with leading zeros say every leading zero with one and the same form of 0, and the rest by the steps above; the last figure is never a leading zero, it is the number: `05` is `oh five`, `0430` is `oh four thirty`, `00` is `zero zero`, `007` is `oh oh seven` and never `zero oh seven`. The last two figures of a pair in step 4 are said this way too, so `1905` is `nineteen oh five` and not `nineteen five`.

A mark is said in any of its forms, and the figures after it as above: `2.5` is `two point five`. An empty form leaves the mark unsaid. In Serbian, `9-8` reads `devet osam` and `9-0` reads `devet nula`. After marks listed in `elideZeroAfter`, an all-zero group can be left unsaid, so English `4:00` can read `four`.

A group mark is a group only when exactly three figures follow it, every time: `3.000` is `tres mil`, while `1.5` is never `quince`. Where a group mark is also a mark of its own, both readings are offered. Any number of figures may stand before the first group mark. Groups may end in one mark the language lists in `marks` and not in `groups`, said as marks are: `1,000.5` is `one thousand point five`, `3.000,5` is `tres mil coma cinco`; after a second such mark the groups are not read as groups, so the token is read mark by mark if the language lists every one of its marks in `marks`, and otherwise has no reading: `3.000,5,5` is `tres punto cero cero cero coma cinco coma cinco`, and `1,000.5.5` has no reading.

An ordinal says the number, then puts a stem of the number its last word says in place of that word, and adds an ending: `twenty-first`, `dve hiljade šesnaeste`, `hiljadu devetstote`. A number without a stem of its own keeps its word as the stem. An ordinal mark makes the number an ordinal only: `21st` is not `twenty-one`. An ordinal mark of `""` makes every number an ordinal as well as a cardinal. That is Serbian, whose ordinal mark is a full stop (`25. мај`), and a full stop cannot be told from the end of a sentence, by a reader of the text or by the recogniser. So a Serbian reader is not held to cardinal or ordinal, nor to the case or gender of either.

A sign is said after the number, in any of its forms: `$12` is `twelve dollars`, and `twelve` alone is not. A sign between two numbers belongs to the one before it (`12$5` is `twelve dollars five`), and of two signs between them each belongs to the number it touches (`12$%5` is `twelve dollars five percent`), and a number with a sign on each side has no reading.

#### How readings are compared

A reading matches a run of words on the other side when the run's words, each normalised as every word is and then joined, equal the reading's words joined and normalised. Equal, not alike: `thirty-five` is close to `thirty-four` and does not read `34`. A word that normalises to nothing, such as a lone `$`, is passed over (see "Tokens with no letters in them") and is never part of a run, so `$` `12` does not read `$12`.

Two tokens with figures match when they are equal once normalised, signs included, or, given a language, when they share a reading: `1,000` and `1000`, `4:30` and `4.30`, `3.000` and `3000`. Between two tokens a mark said as nothing still stands between the numbers either side of it, so `1.05` (`one oh five`, with the point unsaid) is not `105` (`one oh five` as a pair).

A token with figures matches a run of words on the other side that, joined and normalised, equals it, with a language or without one: `COVID 19` for `COVID-19`, `catch 22` for `Catch-22`, `1 2 3 4` for `1234`. A run that mixes words and figures (`two thousand 13`) is neither this nor a reading, and does not match `2013`.

The alignment asks a token with figures against runs as long as its longest reading, or as it has characters, cut as every word is compared (see "Comparing two words"), whichever is more, and these may be longer than `vouched_join_span`.

Readings are matched, not listed. A Serbian number may be said in tens of thousands of ways, since every word of it takes its own case and gender, so the ways of saying a token are kept as the choices each word offers, and a run of words is checked against those choices as it is read. The time this takes grows with the length of the token and of the run, not with the number of readings, and no token is too long to read.

Every way of saying a number is offered, because a reader who says any of them has said it. One that nobody uses (`twenty hundred` for 2000, `cien cincuenta`) costs nothing, since a reading is only ever compared with what is printed.

Set `Numerals(language: "spa", romanAndLetterCodes: true)` to enable the following readings.
With `romanPlaces`, a canonical uppercase Roman numeral from I through MMMCMXCIX
uses the language’s readings for the corresponding digits. In Spanish, `XIX` reads as `diecinueve`.
`romanMinLength` defaults to one. Polish sets it to two so the conjunction `I`
keeps its ordinary spelling while `III` can be read as `trzecim`.
The `letterNames` table adds spoken names for a sequence of letters in a token with
digits. Spanish `B2` accepts both `b dos` and `be dos`. A letter by itself keeps its
ordinary spelling. Literal spellings match first, so `MI casa` still matches `mi casa`.
A spoken letter name and number need a word boundary, as in `de dos` for `D2`.
The letters in `preserveLetters` keep their marks when comparing
codes and their readings, so Spanish `Ñ2` and `N2` stay distinct.

#### Not covered

These match only the same figures, or nothing:

- approximate numbers (`педесетак` for `50`);
- units written short (`kg`);
- decades written with letters (`1990s`, `70s`);
- Spanish ordinals (`1.º`);
- reading ranges as ranges or fractions as fractions (`10-14`, `24/7`);
- a sign a recogniser writes besides saying its word (`$45 Australian dollars`);
- a minus (`-5` is `5`).

An unmatched printed token with figures is weighed as one word when time is shared out, however long its reading.

### Tokens with no letters in them

A stray mark, or a token a recogniser emitted for a noise normalises to nothing. Joining onto one is free — it adds nothing to the joined string, so it cannot lower the likeness — and a free join hands that token's whole stretch of the recording to the word beside it. `From ♪ fairest` would give `From` everything up to `fairest`.

Nothing is being joined there in any case: a join moves a boundary between two words, and that side has no word. Such a token is passed over instead, which is what the skip is for.

### Placing the words that were not matched

Matched words keep the times they were heard at. An unmatched run is shared across the gap between its nearest matched neighbours, by speech weight, so a long word does not get the same slice of a pause as `a`.

A run can be left no gap at all. The recogniser writes `your self` as one word, the alignment matches that word to `self`, and `your` is left between two marks that touch. Spread across nothing it comes out with no length, and no instant of the recording falls inside a word of no length: a mark that runs along the line as the recording plays passes straight over it, every time.

Room then comes from the neighbour that was holding it — the one dwelling longest on each of its own syllables. A word the recogniser ran another word into keeps both their sounds and so reads as unnaturally slow; its neighbour on the other side is saying only itself.

The same sharing happens inside a single match when several written words were heard as one: `every where` written down as `everywhere`. Given the whole of it, they would lie on top of one another and the first would have nothing left once the ends are tidied.

### Comparing two words

A word is compared character by character, a character being a letter together with the combining marks and joiners that follow it, cut by this library's own rule rather than the platform's, so that every port cuts a word alike. `normalize` keeps letters, figures, a mark standing between two figures and a sign touching a figure, lowercased. Elision marks and punctuation are exactly what a recogniser drops or invents, so comparing without them compares what was actually said. A mark between figures is said, so it stays: `2.5` is not `25`; so is a sign: `$12` is not `12`.

A word with figures in it is never merely alike another: `1983` and `1985` share three figures of four and are different years. It matches only an equal word or, given a language, the words that say it.

`similarity` is edit distance over the longer length: `1` for identical, `0` for nothing in common.

## What is shared with the other ports

Four things live as data rather than as code, so that a port in another language reads them instead of holding its own copy.

`Sources/ReadAlign/Resources/rules.yaml` holds every number the alignment is tuned to: the two bars, the price of a gap and of a bad pair, the shortest span a word can be found at, the letters the English weighting counts as vowels, the letters that carry their mark through the letter itself, the marks that join one consonant to the next, the six that decide how a word is held through the silence after it and widened into the silence around it, and the four that decide where a recording is cut into pieces. Changing one of them changes every port, rather than leaving them quietly apart.

Where a word is cut into letters is in there too, and it has to be. Every platform answers that question, and they answer it differently and at different vintages: one cuts a zero-width joiner away from the word it joins, another breaks a joined pair of consonants in two, and a third answers whatever the phone's operating system happens to know. A library whose whole claim is that three ports read one word cannot leave that to the platform, so the cutting is done here, by rules written down, and pinned letter by letter in the cases.

`Sources/ReadAlign/Resources/numbers.yaml` holds how each language says a number, described under [Numbers](#numbers); the one rule that spells a number from it is code, the same in every port.

`Sources/ReadAlign/Resources/framings.yaml` holds the silences a recording is heard again in, described under [Hearing one recording in several framings](#hearing-one-recording-in-several-framings).

One thing is still the platform's: which general category a character belongs to. The three runtimes carry that table at different Unicode vintages, so a character added to Unicode more recently than the oldest of them may be read as a letter by two ports and not by the third. Across the whole Basic Multilingual Plane that is 137 characters of 50412, all of them recent additions; it is a known edge rather than a disagreement about how words are read.

There is a Python port at [readalign-python](https://github.com/apakabarlabs/readalign-python) and a Kotlin one at [readalign-kotlin](https://github.com/apakabarlabs/readalign-kotlin), both of which sync these files from here and hold their copies against this repository with a test of their own. All three carry the same major and minor version, so equal numbers mean equal behaviour.

The cases live in YAML under `Tests/ReadAlignTests/Resources/`, one file per function, and every port is held to the same ones. What stays in Swift is only the runner.

A case pins what it was written to pin and nothing else: `want` lists spans by word index, with `start` and `end` both optional. Filling the rest in from whatever the code currently returns would record the code's opinion of itself rather than a requirement. What is true of every result — a span for every written word, no span ending before it starts, none of them going backwards — is stated once in the runner instead of being copied into each case. A case that asserts nothing fails, so a mistyped key cannot pass for agreement.

Each case carries a `why`, which is where the reason for it lives.

The corpus is checked by mutation: changing any value in `rules.yaml` must turn it red, and so must removing either empty-token guard, changing which neighbour a swallowed run takes its room from, or ignoring the patch mechanism.

Two things it does not hold, and cannot, because neither reaches the result:

- **The exact price of a bad pair, and of a skip.** As described above, a pair below its bar is never recorded whatever path the table took, so only the ordering matters — two skips have to be worth more than one bad pair. Set them far enough apart to break that ordering and the corpus does go red; move either a little and nothing changes, because nothing can.
- **Widening how far a join may reach.** The join bar rejects the extra material anyway, so a larger `join_span` only permits joins that were already alike enough. Narrowing it is held.

## Install

```swift
.package(url: "https://github.com/apakabarlabs/readalign-swift", from: "0.33.0")
```

Before 1.0, a minor release may change the API. Pin an exact version when that matters to you.

## Develop

```bash
make test-build  # compile the package and tests
make test        # run the shared corpus and Swift-specific tests
make lint        # commentcensor and SwiftLint
make docs        # build the DocC reference with warnings as errors
make build       # run every check and build the package
```

Releases are published by the repository's [Release workflow](https://github.com/apakabarlabs/readalign-swift/actions/workflows/release.yml), after it repeats the complete build.

## Documentation

The [Swift-DocC API reference](https://apakabarlabs.github.io/readalign-swift/documentation/readalign/)
is generated from the public API on every push to `main`.

## Lines of Code

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/apakabarlabs/readalign-swift/main/.github/loc-history-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/apakabarlabs/readalign-swift/main/.github/loc-history-light.svg">
  <img alt="Lines of Code graph" src="https://raw.githubusercontent.com/apakabarlabs/readalign-swift/main/.github/loc-history-light.svg">
</picture>
