import Foundation

/// What is remembered between launches: which revision of each step was completed, and the
/// version that last finished a flow.
public protocol FlowStore: AnyObject {
    func completedRevision(of stepID: String) -> Int?
    func setCompletedRevision(_ revision: Int, of stepID: String)
    var lastFinishedVersion: FlowVersion? { get set }
}

public extension FlowStore {
    /// Marks steps as done without showing them, e.g. when a legacy "onboarding seen" key is found.
    func markCompleted(_ steps: [FlowStep]) {
        for step in steps { setCompletedRevision(step.revision, of: step.id) }
    }
}

/// For tests and previews.
public final class InMemoryFlowStore: FlowStore {
    private var revisions: [String: Int]
    public var lastFinishedVersion: FlowVersion?

    public init(revisions: [String: Int] = [:], lastFinishedVersion: FlowVersion? = nil) {
        self.revisions = revisions
        self.lastFinishedVersion = lastFinishedVersion
    }

    public func completedRevision(of stepID: String) -> Int? { revisions[stepID] }
    public func setCompletedRevision(_ revision: Int, of stepID: String) { revisions[stepID] = revision }
}

/// Keys shared by the key-value stores, under one prefix so an app can hold several flows apart.
struct FlowStoreKeys {
    let prefix: String
    var revisions: String { prefix + ".completedRevisions" }
    var lastVersion: String { prefix + ".lastFinishedVersion" }
}

/// Per-device storage. The default: pages that set device settings must be asked on each device.
public final class UserDefaultsFlowStore: FlowStore {
    private let defaults: UserDefaults
    private let keys: FlowStoreKeys

    public init(defaults: UserDefaults = .standard, keyPrefix: String = "pvonboarding") {
        self.defaults = defaults
        self.keys = FlowStoreKeys(prefix: keyPrefix)
    }

    public func completedRevision(of stepID: String) -> Int? {
        (defaults.dictionary(forKey: keys.revisions) as? [String: Int])?[stepID]
    }

    public func setCompletedRevision(_ revision: Int, of stepID: String) {
        var all = defaults.dictionary(forKey: keys.revisions) as? [String: Int] ?? [:]
        all[stepID] = revision
        defaults.set(all, forKey: keys.revisions)
    }

    public var lastFinishedVersion: FlowVersion? {
        get { defaults.string(forKey: keys.lastVersion).flatMap(FlowVersion.init) }
        set { defaults.set(newValue?.description, forKey: keys.lastVersion) }
    }
}

#if canImport(Darwin) && !os(watchOS)
/// Storage that follows the user's iCloud account, for steps that need not be repeated per device.
public final class UbiquitousFlowStore: FlowStore {
    private let store: NSUbiquitousKeyValueStore
    private let keys: FlowStoreKeys

    public init(store: NSUbiquitousKeyValueStore = .default, keyPrefix: String = "pvonboarding") {
        self.store = store
        self.keys = FlowStoreKeys(prefix: keyPrefix)
    }

    public func completedRevision(of stepID: String) -> Int? {
        (store.dictionary(forKey: keys.revisions) as? [String: Int])?[stepID]
    }

    public func setCompletedRevision(_ revision: Int, of stepID: String) {
        var all = store.dictionary(forKey: keys.revisions) as? [String: Int] ?? [:]
        // Another device may have completed a later revision; never move backwards.
        all[stepID] = max(revision, all[stepID] ?? 0)
        store.set(all, forKey: keys.revisions)
    }

    public var lastFinishedVersion: FlowVersion? {
        get { store.string(forKey: keys.lastVersion).flatMap(FlowVersion.init) }
        set { store.set(newValue?.description, forKey: keys.lastVersion) }
    }
}
#endif
