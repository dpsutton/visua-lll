import Testing
@testable import LLLCore

@Test
func targetVersionIsRecorded() async throws {
    #expect(LLLCoreInfo.targetLLLVersion == "1.9.0")
}
