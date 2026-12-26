import Foundation
import Testing

@testable import ReadAlign

struct FramingCase: Codable, CustomTestStringConvertible {
    let name: String
    let why: String
    let sampleRate: Double
    let samples: [Float]
    let lead: TimeInterval
    let tail: TimeInterval
    let want: [Float]

    var testDescription: String { name }

    enum CodingKeys: String, CodingKey {
        case name
        case why
        case sampleRate = "sample_rate"
        case samples
        case lead
        case tail
        case want
    }
}

struct FramingSection: Codable {
    let section: String
    let cases: [FramingCase]
}

struct FramingFile: Codable {
    let framings: [[TimeInterval]]
    let tests: [FramingSection]
}

struct FramingTests {
    static let file = Corpus.load("framing_tests.yaml", as: FramingFile.self)

    @Test
    func listsEveryLeadWithEveryTail() {
        #expect(Framing.all.map { [$0.lead, $0.tail] } == Self.file.framings)
    }

    @Test(arguments: file.tests.flatMap(\.cases))
    func framesAsTheCorpusSays(framingCase: FramingCase) {
        let framing = Framing(lead: framingCase.lead, tail: framingCase.tail)
        #expect(
            framing.framed(framingCase.samples, sampleRate: framingCase.sampleRate)
                == framingCase.want
        )
    }
}
