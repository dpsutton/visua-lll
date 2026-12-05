import Testing
@testable import LLLClient

@Test
func coreVersionMatchesCore() async throws {
    #expect(LLLClientInfo.coreVersion == "1.9.0")
}
