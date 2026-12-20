import Foundation
import Testing

@testable import Stats

@Suite("App configuration")
struct AppConfigurationTests {
    @Test("bundle identifier is com.wyattjoh.stats")
    func bundleIdentifier() {
        #expect(Bundle.main.bundleIdentifier == "com.wyattjoh.stats")
    }

    @Test("app runs as an agent without a Dock icon")
    func isAgentApp() {
        let isAgent = Bundle.main.object(forInfoDictionaryKey: "LSUIElement") as? Bool
        #expect(isAgent == true)
    }
}
