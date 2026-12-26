import Foundation
import SwiftEmbed

/// Silence put before and after a recording, so that one and the same speech can be heard
/// in each of the framings a speaker might have given it.
public struct Framing: Hashable, Sendable, Codable {
    public let lead: TimeInterval
    public let tail: TimeInterval

    public init(lead: TimeInterval, tail: TimeInterval) {
        self.lead = lead
        self.tail = tail
    }

    /// Every lead of `framings.yaml` with every tail of it, leads first.
    public static let all: [Framing] = silences.leads.flatMap { lead in
        silences.tails.map { tail in Framing(lead: lead, tail: tail) }
    }

    struct Silences: Codable {
        let leads: [TimeInterval]
        let tails: [TimeInterval]
    }

    static let silences: Silences = Embedded.getYAML(Bundle.module, path: "framings.yaml")

    /// How many samples of silence go before the recording and after it, each counted to the
    /// nearest whole sample, for a caller that keeps its samples in a buffer of its own.
    public func silence(at sampleRate: Double) -> (before: Int, after: Int) {
        (Self.count(of: lead, at: sampleRate), Self.count(of: tail, at: sampleRate))
    }

    /// The samples with digital silence of `lead` before them and `tail` after them.
    public func framed(_ samples: [Float], sampleRate: Double) -> [Float] {
        let silence = silence(at: sampleRate)
        return [Float](repeating: 0, count: silence.before) + samples
            + [Float](repeating: 0, count: silence.after)
    }

    static func count(of seconds: TimeInterval, at sampleRate: Double) -> Int {
        Int((seconds * sampleRate).rounded(.toNearestOrAwayFromZero))
    }
}
