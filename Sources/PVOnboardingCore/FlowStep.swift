import Foundation

/// Something the app reports while it is running, such as "plus.unlocked" or "game.firstExit".
/// Steps of kind `.moment` wait for one.
public struct FlowEvent: Hashable, Sendable, RawRepresentable, ExpressibleByStringLiteral {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }
}

/// What a step is for. The kind fixes when a step is offered and where it sits in the queue:
/// required steps first, then what's new, then first-run onboarding.
public enum FlowStepKind: Hashable, Sendable {
    /// Must be answered before the app is used: a settings reset notice, a migration. Never skippable.
    case required
    /// Shown once to someone upgrading across `version`. Never shown to a fresh install.
    case whatsNew(FlowVersion)
    /// Shown once to a fresh install.
    case onboarding
    /// Shown once, the first time the app reports the event: a setup page after a purchase, a tip
    /// after a first save state. Never part of the launch queue, for new and existing installs alike.
    case moment(FlowEvent)

    var rank: Int {
        switch self {
        case .required: return 0
        case .whatsNew: return 1
        case .onboarding: return 2
        case .moment: return 3
        }
    }
}

/// What the app knows at launch, for deciding which steps apply.
public struct FlowContext: Sendable {
    /// No earlier version ran here and the app found no data of its own.
    public var isFreshInstall: Bool
    /// The version that last finished a flow, or nil when none has (a fresh install, or an install
    /// from before this framework).
    public var previousVersion: FlowVersion?
    public var currentVersion: FlowVersion
    /// App-supplied facts for conditions, such as "iCloudAvailable" or "jitSupported".
    public var facts: [String: Bool]

    public init(isFreshInstall: Bool, previousVersion: FlowVersion?, currentVersion: FlowVersion,
                facts: [String: Bool] = [:]) {
        self.isFreshInstall = isFreshInstall
        self.previousVersion = previousVersion
        self.currentVersion = currentVersion
        self.facts = facts
    }

    /// Builds the context from what the store remembers.
    ///
    /// - Parameter hasPriorData: the app's own evidence that it ran here before this framework
    ///   existed (a non-empty library, a legacy "seen" key). It stops an existing user from being
    ///   treated as new.
    public init(store: FlowStore, currentVersion: FlowVersion, hasPriorData: Bool, facts: [String: Bool] = [:]) {
        let previous = store.lastFinishedVersion
        self.init(isFreshInstall: previous == nil && !hasPriorData, previousVersion: previous,
                  currentVersion: currentVersion, facts: facts)
    }

    public func fact(_ name: String) -> Bool { facts[name] ?? false }
}

/// One page or notice. Pure data: the host maps `id` to a view.
public struct FlowStep: Identifiable, Sendable {
    /// Stable across releases; it is the key completion is stored under.
    public let id: String
    public let kind: FlowStepKind
    /// Raise it to show a completed step again (a `required` or `whatsNew` step whose content changed).
    public let revision: Int
    /// The first step with this set releases the hold on local network use (see `FlowEngine.localNetworkAllowed`).
    public let needsLocalNetwork: Bool
    /// An extra test on top of the kind's own rule. False drops the step from this launch's queue
    /// without marking it complete.
    public let condition: @Sendable (FlowContext) -> Bool

    public init(id: String, kind: FlowStepKind, revision: Int = 1, needsLocalNetwork: Bool = false,
                condition: @escaping @Sendable (FlowContext) -> Bool = { _ in true }) {
        self.id = id
        self.kind = kind
        self.revision = revision
        self.needsLocalNetwork = needsLocalNetwork
        self.condition = condition
    }

    /// A required step cannot be skipped or backed out of.
    public var isBlocking: Bool { kind == .required }
}
