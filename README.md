# PVOnboarding

Use PVOnboardingCore for persistence and eligibility, and PVOnboarding for SwiftUI on iOS 17, Catalyst 17, tvOS 17, macOS 14 and visionOS 1.

Build a FlowEngine.setup with stable step identifiers, a unique defaults prefix and the old completion key. Pass evidence of an existing library as hasPriorData. For a manual Settings presentation pass replay: true to isolate progress. Use FlowEngine(event:steps:context:store:) for contextual moments without changing the launch version.

Keep a FlowCoordinator in State for each presentation. Use .flowHost for a full-screen presentation (a sheet on macOS) or FlowHost inside an existing app sheet. Switch on the step ID to supply a FlowPage or custom content. The app owns routing, deciding when presentation is safe, and deferring discovery until localNetworkAllowed. Write draft settings in onContinue. Skip and Skip All never call it. Required pages have no skip or back action. Call next only after a required operation succeeds.

## Installation

Add the package to your SwiftPM manifest.

```swift
.package(url: "https://github.com/Provenance-Emu/PVOnboarding.git", exact: "1.0.0")
```

Add the products to the targets that use them.

```swift
.product(name: "PVOnboardingCore", package: "PVOnboarding"),
.product(name: "PVOnboarding", package: "PVOnboarding")
```

Import both modules when constructing a flow in SwiftUI. Foundation-only clients can use PVOnboardingCore on its own.

Run `swift test` on macOS to check ordering, progress, resume, replay, network gating and required steps.
