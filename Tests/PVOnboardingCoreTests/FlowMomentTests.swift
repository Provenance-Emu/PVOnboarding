import XCTest
@testable import PVOnboardingCore

final class FlowMomentTests: XCTestCase {
    private let v10 = FlowVersion(1, 0)

    private let steps: [FlowStep] = [
        FlowStep(id: "welcome", kind: .onboarding),
        FlowStep(id: "plus-setup", kind: .moment("plus.unlocked")),
        FlowStep(id: "plus-sync", kind: .moment("plus.unlocked"), condition: { $0.fact("hasNearbyPeer") }),
        FlowStep(id: "save-state-tip", kind: .moment("saveState.first")),
        FlowStep(id: "reset-notice", kind: .required)
    ]

    private func context(_ store: FlowStore, facts: [String: Bool] = [:]) -> FlowContext {
        FlowContext(store: store, currentVersion: v10, hasPriorData: false, facts: facts)
    }

    func testLaunchFlowNeverIncludesMoments() {
        let store = InMemoryFlowStore()
        let engine = FlowEngine(steps: steps, context: context(store), store: store)
        XCTAssertEqual(engine.queue.map(\.id), ["reset-notice", "welcome"])
    }

    func testEventFlowHoldsOnlyThatEventsStepsInRegistrationOrder() {
        let store = InMemoryFlowStore()
        let engine = FlowEngine(event: "plus.unlocked", steps: steps,
                                context: context(store, facts: ["hasNearbyPeer": true]), store: store)
        XCTAssertEqual(engine.queue.map(\.id), ["plus-setup", "plus-sync"])
        XCTAssertTrue(engine.canSkip)
    }

    func testConditionDropsAMomentWithoutCompletingIt() {
        let store = InMemoryFlowStore()
        let engine = FlowEngine(event: "plus.unlocked", steps: steps, context: context(store), store: store)
        XCTAssertEqual(engine.queue.map(\.id), ["plus-setup"])
        XCTAssertNil(store.completedRevision(of: "plus-sync"))
    }

    func testACompletedMomentIsNotOfferedAgain() {
        let store = InMemoryFlowStore()
        let first = FlowEngine(event: "plus.unlocked", steps: steps, context: context(store), store: store)
        first.next()
        XCTAssertFalse(first.isPresenting)
        let second = FlowEngine(event: "plus.unlocked", steps: steps, context: context(store), store: store)
        XCTAssertFalse(second.isPresenting)
    }

    func testAnUnknownEventPresentsNothing() {
        let store = InMemoryFlowStore()
        let engine = FlowEngine(event: "nothing.registered", steps: steps, context: context(store), store: store)
        XCTAssertFalse(engine.isPresenting)
    }

    /// A moment can fire before the launch flow has ever finished. It must not record a finished
    /// version, or the next launch would treat a fresh install as an upgrade and drop onboarding.
    func testFinishingAMomentLeavesTheInstallFresh() {
        let store = InMemoryFlowStore()
        let moment = FlowEngine(event: "saveState.first", steps: steps, context: context(store), store: store)
        moment.next()
        _ = FlowEngine(event: "nothing.registered", steps: steps, context: context(store), store: store)
        XCTAssertNil(store.lastFinishedVersion)
        let launch = FlowEngine(steps: steps, context: context(store), store: store)
        XCTAssertEqual(launch.queue.map(\.id), ["reset-notice", "welcome"])
    }

    func testRaisingTheRevisionOffersAMomentAgain() {
        let store = InMemoryFlowStore(revisions: ["plus-setup": 1])
        let revised = [FlowStep(id: "plus-setup", kind: .moment("plus.unlocked"), revision: 2)]
        let engine = FlowEngine(event: "plus.unlocked", steps: revised, context: context(store), store: store)
        XCTAssertEqual(engine.queue.map(\.id), ["plus-setup"])
    }
}
