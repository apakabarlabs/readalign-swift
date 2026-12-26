extension Alignment {
    func vouches(
        written: ArraySlice<String>,
        heard: ArraySlice<String>,
        after previous: String?
    ) -> Bool {
        written.allSatisfy { !$0.isEmpty } && heard.allSatisfy { !$0.isEmpty }
            && equivalent?(written.joined(), heard.joined(), previous) == true
    }

    func spelledOut(_ parts: ArraySlice<String>, as heard: String) -> Bool {
        joinable(parts) && !heard.isEmpty
            && TranscriptAligner.fold(parts.joined()) == TranscriptAligner.fold(heard)
    }

    func written(_ parts: ArraySlice<String>, together token: String) -> Bool {
        guard Numerals.hasFigures(token) || parts.contains(where: Numerals.hasFigures) else {
            return false
        }
        return !token.isEmpty && parts.allSatisfy { !$0.isEmpty }
            && codeForm(parts.joined()) == codeForm(token)
    }
}
