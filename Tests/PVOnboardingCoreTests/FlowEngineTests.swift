import XCTest
@testable import PVOnboardingCore

final class FlowEngineTests: XCTestCase {
    private let v34 = FlowVersion(3, 4)

    private let steps: [FlowStep] = [
        FlowStep(id: "welcome", kind: .onboarding),
        FlowStep(id: "new-3.4-sharing", kind: .whatsNew(FlowVersion(3, 4))),
        FlowStep(id: "sharing", kind: .onboarding, needsLocalNetwork: true),
        FlowStep(id: "reset-notice", kind: .required),
        FlowStep(id: "new-3.3", kind: .whatsNew(FlowVersion(3, 3))),
        FlowStep(id: "add-games", kind: .onboarding, needsLocalNetwork: true)
    ]

    private func fresh(_ store: FlowStore = InMemoryFlowStore()) -> FlowEngine {
        FlowEngine(steps: steps, context: FlowContext(store: store, currentVersion: v34, hasPriorData: false), store: store)
    }

    private func ids(_ engine: FlowEngine) -> [String] { engine.queue.map(\.id) }

    // MARK: Queue

    func testFreshInstallGetsRequiredThenOnboardingInRegistrationOrder() {
        XCTAssertEqual(ids(fresh()), ["reset-notice", "welcome", "sharing", "add-games"])
    }

    func testUpgraderGetsRequiredThenWhatsNewOldestFirstAndNoOnboarding() {
        let store = InMemoryFlowStore(lastFinishedVersion: FlowVersion(3, 2))
        let engine = FlowEngine(steps: steps, context: FlowContext(store: store, currentVersion: v34, hasPriorData: true), store: store)
        XCTAssertEqual(ids(engine), ["reset-notice", "new-3.3", "new-3.4-sharing"])
    }

    func testUpgraderOnlySeesNotesNewerThanTheVersionLastFinished() {
        let store = InMemoryFlowStore(revisions: ["reset-notice": 1], lastFinishedVersion: FlowVersion(3, 3, 2))
        let engine = FlowEngine(steps: steps, context: FlowContext(store: store, currentVersion: FlowVersion(3, 4, 1), hasPriorData: true), store: store)
        XCTAssertEqual(ids(engine), ["new-3.4-sharing"])
    }

    func testPatchUpdateWithinAFinishedMinorShowsNothing() {
        let store = InMemoryFlowStore(revisions: ["reset-notice": 1], lastFinishedVersion: v34)
        let engine = FlowEngine(steps: steps, context: FlowContext(store: store, currentVersion: FlowVersion(3, 4, 2), hasPriorData: true), store: store)
        XCTAssertFalse(engine.isPresenting)
    }

    func testExistingUserFromBeforeTheFrameworkSeesOnlyTheCurrentReleaseLine() {
        let store = InMemoryFlowStore(revisions: ["reset-notice": 1])
        let engine = FlowEngine(steps: steps, context: FlowContext(store: store, currentVersion: FlowVersion(3, 4, 1), hasPriorData: true), store: store)
        XCTAssertEqual(ids(engine), ["new-3.4-sharing"])
    }

    func testNotesForAFutureVersionAreNotShown() {
        let store = InMemoryFlowStore(revisions: ["reset-notice": 1], lastFinishedVersion: FlowVersion(3, 2))
        let engine = FlowEngine(steps: steps, context: FlowContext(store: store, currentVersion: FlowVersion(3, 3), hasPriorData: true), store: store)
        XCTAssertEqual(ids(engine), ["new-3.3"])
    }

    func testConditionDropsAStepWithoutCompletingIt() {
        let store = InMemoryFlowStore()
        let gated = [FlowStep(id: "icloud", kind: .onboarding) { $0.fact("iCloudAvailable") }]
        let off = FlowEngine(steps: gated, context: FlowContext(store: store, currentVersion: v34, hasPriorData: false), store: store)
        XCTAssertFalse(off.isPresenting)
        XCTAssertNil(store.completedRevision(of: "icloud"))
    }

    func testRevisionBumpShowsACompletedStepAgain() {
        let store = InMemoryFlowStore(revisions: ["reset-notice": 1], lastFinishedVersion: v34)
        let bumped = [FlowStep(id: "reset-notice", kind: .required, revision: 2)]
        let engine = FlowEngine(steps: bumped, context: FlowContext(store: store, currentVersion: v34, hasPriorData: true), store: store)
        XCTAssertEqual(ids(engine), ["reset-notice"])
    }

    // MARK: Walking

    func testNextCompletesEachStepAndFinishingRecordsTheVersion() {
        let store = InMemoryFlowStore()
        let engine = fresh(store)
        XCTAssertNil(store.lastFinishedVersion)
        for _ in engine.queue { engine.next() }
        XCTAssertFalse(engine.isPresenting)
        XCTAssertEqual(store.lastFinishedVersion, v34)
        XCTAssertEqual(store.completedRevision(of: "add-games"), 1)
    }

    func testRequiredStepCannotBeSkippedBackedOutOfOrSkippedPast() {
        let engine = fresh()
        XCTAssertEqual(engine.current?.id, "reset-notice")
        XCTAssertFalse(engine.canSkip)
        engine.skip()
        engine.skipAll()
        XCTAssertEqual(engine.current?.id, "reset-notice")
        engine.next()
        XCTAssertEqual(engine.current?.id, "welcome")
        XCTAssertFalse(engine.canGoBack, "Back must not return to a required step")
    }

    func testBackMovesWithinOnboarding() {
        let engine = fresh()
        engine.next(); engine.next()
        XCTAssertEqual(engine.current?.id, "sharing")
        XCTAssertTrue(engine.canGoBack)
        engine.back()
        XCTAssertEqual(engine.current?.id, "welcome")
    }

    func testSkipAllCompletesTheRestAndFinishes() {
        let store = InMemoryFlowStore()
        let engine = fresh(store)
        engine.next()
        engine.skipAll()
        XCTAssertFalse(engine.isPresenting)
        XCTAssertEqual(store.completedRevision(of: "add-games"), 1)
        XCTAssertEqual(store.lastFinishedVersion, v34)
    }

    func testKilledMidFlowResumesAtTheFirstStepNotCompleted() {
        let store = InMemoryFlowStore()
        let first = fresh(store)
        first.next(); first.next()
        let relaunched = fresh(store)
        XCTAssertEqual(ids(relaunched), ["sharing", "add-games"])
    }

    func testFinishedFreshInstallIsNotShownOnboardingAgain() {
        let store = InMemoryFlowStore()
        fresh(store).skipAllAfterRequired()
        XCTAssertFalse(fresh(store).isPresenting)
    }

    func testLegacySeenKeyMigratesByMarkingOnboardingComplete() {
        let store = InMemoryFlowStore()
        store.markCompleted(steps.filter { $0.kind == .onboarding })
        let engine = FlowEngine(steps: steps, context: FlowContext(store: store, currentVersion: v34, hasPriorData: true), store: store)
        XCTAssertEqual(ids(engine), ["reset-notice", "new-3.4-sharing"])
    }

    // MARK: Local network hold

    func testLocalNetworkIsHeldUntilAStepThatNeedsItIsReached() {
        let engine = fresh()
        XCTAssertFalse(engine.localNetworkAllowed)
        engine.next()
        XCTAssertFalse(engine.localNetworkAllowed, "welcome must not cause the permission alert")
        engine.next()
        XCTAssertEqual(engine.current?.id, "sharing")
        XCTAssertTrue(engine.localNetworkAllowed)
        engine.back()
        XCTAssertTrue(engine.localNetworkAllowed, "once released, the hold stays released")
    }

    func testLocalNetworkIsAllowedAfterSkipAllAndWhenNothingPresents() {
        let engine = fresh()
        engine.next()
        engine.skipAll()
        XCTAssertTrue(engine.localNetworkAllowed)
        let store = InMemoryFlowStore(revisions: ["reset-notice": 1], lastFinishedVersion: v34)
        let idle = FlowEngine(steps: steps, context: FlowContext(store: store, currentVersion: v34, hasPriorData: true), store: store)
        XCTAssertTrue(idle.localNetworkAllowed)
    }

    func testAllowLocalNetworkReleasesTheHoldEarly() {
        let engine = fresh()
        engine.allowLocalNetwork()
        XCTAssertTrue(engine.localNetworkAllowed)
    }
}

private extension FlowEngine {
    func skipAllAfterRequired() {
        while current?.isBlocking == true { next() }
        skipAll()
    }
}
