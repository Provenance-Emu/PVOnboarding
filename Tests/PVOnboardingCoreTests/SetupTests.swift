import XCTest
import PVOnboardingCore

final class SetupTests: XCTestCase {
    func testLegacyAndReplay() {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        func setup(_ replay: Bool = false) -> FlowEngine {
            .setup(steps: [.init(id: "welcome", kind: .onboarding),
                           .init(id: "add", kind: .onboarding, needsLocalNetwork: true)],
                   prefix: "test", legacyKey: "seen", replay: replay, defaults: defaults)
        }
        let first = setup()
        XCTAssertFalse(first.localNetworkAllowed)
        first.next()
        XCTAssertEqual(setup().current?.id, "add")
        XCTAssertTrue(setup().localNetworkAllowed)
        setup(true).skipAll()
        XCTAssertEqual(setup().current?.id, "add")
        defaults.set(true, forKey: "seen")
        XCTAssertFalse(setup().isPresenting)
        XCTAssertEqual(setup(true).current?.id, "welcome")
    }
}
