import SwiftUI
import PVOnboardingCore

/// One stable session per presentation. Keep this in State when presenting a custom cover.
@MainActor @Observable
public final class FlowCoordinator {
    private let engine: FlowEngine
    public private(set) var current: FlowStep?
    public private(set) var localNetworkAllowed: Bool
    public var isPresenting: Bool { current != nil }
    public var canGoBack: Bool { current != nil && engine.canGoBack }
    public var canSkip: Bool { current != nil && engine.canSkip }
    public var count: Int { engine.queue.count }
    public var position: Int { current == nil ? count : engine.index + 1 }

    public init(_ engine: FlowEngine) {
        self.engine = engine
        current = engine.current
        localNetworkAllowed = engine.localNetworkAllowed
    }

    public func next() { engine.next(); refresh() }
    public func back() { engine.back(); refresh() }
    public func skip() { engine.skip(); refresh() }
    public func skipAll() { engine.skipAll(); refresh() }
    public func allowLocalNetwork() { engine.allowLocalNetwork(); refresh() }

    private func refresh() {
        current = engine.current
        localNetworkAllowed = engine.localNetworkAllowed
    }
}

/// Embedded host for apps that already own sheet routing. Each step gets fresh view state.
@MainActor
public struct FlowHost<Page: View>: View {
    @State private var flow: FlowCoordinator
    private let finish: () -> Void
    private let page: (FlowStep, FlowCoordinator) -> Page

    public init(_ flow: FlowCoordinator, onFinish: @escaping () -> Void,
                @ViewBuilder page: @escaping (FlowStep, FlowCoordinator) -> Page) {
        _flow = State(initialValue: flow)
        finish = onFinish
        self.page = page
    }

    public var body: some View {
        Group {
            if let step = flow.current {
                page(step, flow)
                    .id(step.id)
                    #if os(tvOS)
                    .onExitCommand {
                        if flow.canGoBack { flow.back() }
                        else { flow.skipAll() }
                    }
                    #endif
            } else {
                Color.clear
            }
        }
        .interactiveDismissDisabled(flow.isPresenting)
        .onChange(of: flow.isPresenting, initial: true) { _, presenting in
            if !presenting { finish() }
        }
    }
}

public extension View {
    @MainActor
    func flowHost<Page: View>(_ flow: FlowCoordinator, onDismiss: @escaping () -> Void = {},
                              @ViewBuilder page: @escaping (FlowStep, FlowCoordinator) -> Page) -> some View {
        let presented = Binding(get: { flow.isPresenting }, set: { if !$0 { flow.skipAll() } })
        #if os(macOS)
        return sheet(isPresented: presented, onDismiss: onDismiss) {
            FlowHost(flow, onFinish: {}, page: page)
        }
        #else
        return fullScreenCover(isPresented: presented, onDismiss: onDismiss) {
            FlowHost(flow, onFinish: {}, page: page)
        }
        #endif
    }
}

/// The content builder accepts native Labels, Toggles or app-specific rows. Only Continue commits edits.
@MainActor
public struct FlowPage<Rows: View>: View {
    private let flow: FlowCoordinator
    private let symbol: String
    private let title: String
    private let detail: String
    private let primary: String
    private let commit: () -> Void
    private let rows: Rows
    @FocusState private var primaryFocused: Bool

    public init(_ flow: FlowCoordinator, symbol: String, title: String, detail: String,
                primary: String = "Continue", onContinue: @escaping () -> Void = {},
                @ViewBuilder rows: () -> Rows) {
        self.flow = flow
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.primary = primary
        self.commit = onContinue
        self.rows = rows()
    }

    public var body: some View {
        VStack(spacing: 20) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Image(systemName: symbol).font(.largeTitle).foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text(detail).fixedSize(horizontal: false, vertical: true)
                    rows
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            if flow.count > 1 {
                ProgressView(value: Double(flow.position), total: Double(flow.count))
                    .accessibilityLabel("Setup progress")
            }
            Button(action: { commit(); flow.next() }) {
                Text(primary).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .focused($primaryFocused)
            HStack {
                if flow.canGoBack { Button("Back") { flow.back() } }
                Spacer()
                if flow.canSkip {
                    Button("Skip") { flow.skip() }
                    if flow.position < flow.count { Button("Skip All") { flow.skipAll() } }
                }
            }
        }
        .padding()
        .frame(maxWidth: 820)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #if os(tvOS)
        .onAppear { primaryFocused = true }
        #endif
    }
}

public extension FlowPage where Rows == EmptyView {
    init(_ flow: FlowCoordinator, symbol: String, title: String, detail: String,
         primary: String = "Continue") {
        self.init(flow, symbol: symbol, title: title, detail: detail, primary: primary, rows: { EmptyView() })
    }
}
