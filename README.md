# PVOnboarding

First-run onboarding, what's-new pages and required interstitials for iCube and iFly, decided by one engine.

Design: `docs/superpowers/specs/2026-11-21-onboarding-framework-design.md` in Provenance-Emu/iCube.

## Status

- `PVOnboardingCore` (built, tested): `FlowStep`, `FlowContext`, `FlowStore` and `FlowEngine`. Foundation only.
- Moments (built, tested): a `.moment(event)` step is shown once, the first time the app reports the event (`FlowEngine(event:steps:context:store:)`), and never at launch. For a setup page after a purchase or a tip after a first save state.
- The SwiftUI host (`FlowHost`, the stock page, iOS and tvOS presentation) is not built yet.

## Test

```bash
swift test
```
