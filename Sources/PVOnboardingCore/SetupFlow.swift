import Foundation

public extension FlowVersion {
    static var running: FlowVersion {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            .flatMap(FlowVersion.init) ?? FlowVersion(0)
    }
}

public extension FlowEngine {
    /// Use a separate prefix per launch surface. Replay is independent of real completion.
    static func setup(steps: [FlowStep], prefix: String, legacyKey: String,
                      hasPriorData: Bool = false, replay: Bool = false,
                      defaults: UserDefaults = .standard, version: FlowVersion = .running) -> FlowEngine {
        let store: FlowStore = replay ? InMemoryFlowStore() :
            UserDefaultsFlowStore(defaults: defaults, keyPrefix: prefix)
        let existing = !replay && (hasPriorData || defaults.bool(forKey: legacyKey))
        let context = FlowContext(store: store, currentVersion: version, hasPriorData: existing)
        return FlowEngine(steps: steps, context: context, store: store)
    }

    static func shouldPresentAutomatically(_ process: ProcessInfo = .processInfo) -> Bool {
        let args = process.arguments
        if args.contains("-ShowOnboarding") { return true }
        return process.environment["XCTestConfigurationFilePath"] == nil &&
            !args.contains { $0.lowercased().contains("screenshot") || $0.lowercased().contains("uitest") }
    }
}
