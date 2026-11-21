import XCTest
@testable import PVOnboardingCore

final class FlowStoreTests: XCTestCase {
    func testUserDefaultsStoreRoundTripsAndKeepsPrefixesApart() throws {
        let suite = "PVOnboardingCoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = UserDefaultsFlowStore(defaults: defaults, keyPrefix: "a")
        XCTAssertNil(store.completedRevision(of: "welcome"))
        XCTAssertNil(store.lastFinishedVersion)
        store.setCompletedRevision(2, of: "welcome")
        store.lastFinishedVersion = FlowVersion(3, 4, 1)

        let reopened = UserDefaultsFlowStore(defaults: defaults, keyPrefix: "a")
        XCTAssertEqual(reopened.completedRevision(of: "welcome"), 2)
        XCTAssertEqual(reopened.lastFinishedVersion, FlowVersion(3, 4, 1))

        let other = UserDefaultsFlowStore(defaults: defaults, keyPrefix: "b")
        XCTAssertNil(other.completedRevision(of: "welcome"))
        XCTAssertNil(other.lastFinishedVersion)
    }

    func testVersionParsing() {
        XCTAssertEqual(FlowVersion("3.4.1"), FlowVersion(3, 4, 1))
        XCTAssertEqual(FlowVersion("3.4"), FlowVersion(3, 4, 0))
        XCTAssertEqual(FlowVersion("3"), FlowVersion(3))
        XCTAssertEqual(FlowVersion("1.2.0-beta"), FlowVersion(1, 2, 0))
        XCTAssertEqual(FlowVersion("1.2.3.4"), FlowVersion(1, 2, 3))
        XCTAssertNil(FlowVersion(""))
        XCTAssertNil(FlowVersion("beta"))
        XCTAssertLessThan(FlowVersion(3, 9), FlowVersion(3, 10))
    }

    func testFreshInstallNeedsNoStoredVersionAndNoPriorData() {
        let empty = InMemoryFlowStore()
        XCTAssertTrue(FlowContext(store: empty, currentVersion: FlowVersion(1), hasPriorData: false).isFreshInstall)
        XCTAssertFalse(FlowContext(store: empty, currentVersion: FlowVersion(1), hasPriorData: true).isFreshInstall)
        let used = InMemoryFlowStore(lastFinishedVersion: FlowVersion(1))
        XCTAssertFalse(FlowContext(store: used, currentVersion: FlowVersion(1, 1), hasPriorData: false).isFreshInstall)
    }
}
