import XCTest
import PVOnboarding
import PVOnboardingCore

final class CoordinatorTests: XCTestCase {
    @MainActor
    func testRequiredAndNetworkTransitions() async {
        let store = InMemoryFlowStore()
        let flow = FlowCoordinator(FlowEngine(steps: [
            FlowStep(id: "welcome", kind: .onboarding),
            FlowStep(id: "reset", kind: .required),
            FlowStep(id: "games", kind: .onboarding, needsLocalNetwork: true)
        ], context: FlowContext(store: store, currentVersion: FlowVersion(1), hasPriorData: false), store: store))
        flow.skipAll()
        XCTAssertEqual(flow.current?.id, "reset")
        XCTAssertFalse(flow.canSkip)
        flow.next()
        XCTAssertFalse(flow.canGoBack)
        XCTAssertFalse(flow.localNetworkAllowed)
        flow.skip()
        XCTAssertTrue(flow.localNetworkAllowed)
        XCTAssertEqual(flow.position, 3)
        flow.back()
        XCTAssertTrue(flow.localNetworkAllowed)
        XCTAssertEqual(flow.current?.id, "welcome")
        flow.skipAll()
        XCTAssertFalse(flow.isPresenting)
        XCTAssertEqual(store.lastFinishedVersion, FlowVersion(1))
    }
}
