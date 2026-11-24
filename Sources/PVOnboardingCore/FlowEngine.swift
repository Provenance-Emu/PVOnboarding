import Foundation

/// Decides which steps this launch shows and walks through them.
///
/// The queue is fixed when the engine is made: required steps, then what's new (oldest version
/// first), then onboarding, each group in registration order. Completion is written per step as
/// the user moves on, so a flow interrupted by a kill resumes at the first step not yet completed.
///
/// Not thread-safe; the host drives it from the main actor.
public final class FlowEngine {
    public let context: FlowContext
    public let queue: [FlowStep]
    public private(set) var index: Int = 0
    private let store: FlowStore
    private var releasedLocalNetwork = false
    /// Nil for the launch flow.
    public let event: FlowEvent?

    /// The launch flow: required steps, what's new and onboarding.
    public init(steps: [FlowStep], context: FlowContext, store: FlowStore) {
        precondition(Set(steps.map(\.id)).count == steps.count, "FlowStep ids must be unique")
        self.context = context
        self.store = store
        self.event = nil
        self.queue = Self.queue(from: steps, context: context, store: store, event: nil)
        noteCurrentStep()
        if queue.isEmpty { recordFinished() }
    }

    /// The flow for something that just happened: the `.moment(event)` steps not yet completed,
    /// in registration order. Pass the same step list as the launch flow.
    ///
    /// Make one each time the app reports the event; `isPresenting` is false when there is nothing
    /// to show. Finishing it leaves `lastFinishedVersion` alone, so a moment that fires before the
    /// launch flow has run does not turn a fresh install into an upgrade.
    public init(event: FlowEvent, steps: [FlowStep], context: FlowContext, store: FlowStore) {
        precondition(Set(steps.map(\.id)).count == steps.count, "FlowStep ids must be unique")
        self.context = context
        self.store = store
        self.event = event
        self.queue = Self.queue(from: steps, context: context, store: store, event: event)
        noteCurrentStep()
    }

    // MARK: State

    /// The step on screen, or nil once the queue is done.
    public var current: FlowStep? { queue.indices.contains(index) ? queue[index] : nil }

    public var isPresenting: Bool { current != nil }

    /// Whether the app may browse or advertise on the local network.
    ///
    /// False from the start of a flow until a step with `needsLocalNetwork` is reached (or
    /// `allowLocalNetwork()` is called), so the system's permission alert cannot appear over a page
    /// that has not explained it. Always true when no flow is presenting.
    public var localNetworkAllowed: Bool { !isPresenting || releasedLocalNetwork }

    /// Back is offered inside what's new and onboarding, never into or out of a required step.
    public var canGoBack: Bool {
        guard let current, !current.isBlocking, index > 0 else { return false }
        return !queue[index - 1].isBlocking
    }

    public var canSkip: Bool { current.map { !$0.isBlocking } ?? false }

    // MARK: Actions

    /// Completes the current step and moves on.
    public func next() {
        guard let current else { return }
        store.setCompletedRevision(current.revision, of: current.id)
        advance()
    }

    /// Same as `next()` for a step that may be skipped; ignored on a required step.
    public func skip() {
        guard canSkip else { return }
        next()
    }

    public func back() {
        guard canGoBack else { return }
        index -= 1
    }

    /// Completes every remaining step without showing it. Ignored while a required step is current.
    /// Changes no setting: a page writes its setting only when the user continues past it.
    public func skipAll() {
        guard canSkip else { return }
        store.markCompleted(Array(queue[index...]))
        index = queue.count
        recordFinished()
    }

    /// Releases the local network hold early, e.g. when the user turns sharing on.
    public func allowLocalNetwork() { releasedLocalNetwork = true }

    // MARK: Private

    private func advance() {
        index += 1
        noteCurrentStep()
        if current == nil { recordFinished() }
    }

    private func noteCurrentStep() {
        if current?.needsLocalNetwork == true { releasedLocalNetwork = true }
    }

    private func recordFinished() {
        guard event == nil else { return }
        store.lastFinishedVersion = context.currentVersion
    }

    private static func queue(from steps: [FlowStep], context: FlowContext, store: FlowStore,
                              event: FlowEvent?) -> [FlowStep] {
        steps.enumerated()
            .filter { _, step in
                (store.completedRevision(of: step.id) ?? 0) < step.revision
                    && applies(step.kind, context: context, event: event)
                    && step.condition(context)
            }
            .sorted { lhs, rhs in
                let (a, b) = (lhs.element.kind, rhs.element.kind)
                if a.rank != b.rank { return a.rank < b.rank }
                if case .whatsNew(let av) = a, case .whatsNew(let bv) = b, av != bv { return av < bv }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    private static func applies(_ kind: FlowStepKind, context: FlowContext, event: FlowEvent?) -> Bool {
        if let event { return kind == .moment(event) }
        switch kind {
        case .moment:
            return false
        case .required:
            return true
        case .onboarding:
            return context.isFreshInstall
        case .whatsNew(let version):
            guard !context.isFreshInstall, version <= context.currentVersion else { return false }
            // An install from before this framework has no recorded version: show only the notes
            // for the release line it has just landed on, not the whole back catalogue.
            guard let previous = context.previousVersion else {
                return version.isSameMinor(as: context.currentVersion)
            }
            return previous < version
        }
    }
}
