# Places & Wikipedia Deep-Link Integration

This repository contains two connected iOS apps:

1. `PlacesApp` (backed by the local Swift package `PlacesKit`) — a SwiftUI app
   that loads a remote list of locations, displays them on an interactive list
   and map, lets the user find or enter custom locations, and opens any
   location directly in Wikipedia.
2. A modified copy of `wikipedia-ios` (`releases/2026.12.02`) — extended with
   a small, backwards-compatible change so external deep links can launch
   directly into the Places tab centered on a requested coordinate instead of
   the user's current location.

## Repository Layout

```text
Places/
├── PlacesApp/                  # SwiftUI host, Composition Root, unit & UI tests
│   ├── PlacesApp.xcodeproj
│   └── PlacesApp.xctestplan
└── Packages/
    └── PlacesKit/              # Zero-dependency local Swift package
        ├── Sources/
        │   ├── PlacesDomain/
        │   ├── PlacesData/
        │   └── PlacesPresentation/
        └── Tests/

vendor/
└── wikipedia-ios-releases-2026.12.02/
```

## Running the Project

Requires Xcode 27.2 and an iOS 17.6+ Simulator. `PlacesApp` and `PlacesKit`
have no third-party dependencies and require no external setup.

1. Run Wikipedia's required one-time config script before opening
   `Wikipedia.xcodeproj` (upstream `wikipedia-ios` does not commit
   `Configurations/OpenSourceDebug.xcconfig`, so Xcode will not build without
   generating it first):
   ```bash
   (cd vendor/wikipedia-ios-releases-2026.12.02 && ./scripts/setup_bundle_id ci)
   ```
2. Install the modified Wikipedia app:
   Open `vendor/wikipedia-ios-releases-2026.12.02/Wikipedia.xcodeproj`, select
   the `Wikipedia` scheme, and run it (`Cmd+R`) on your chosen Simulator so
   the `wikipedia://` URL scheme is registered.
3. Run `PlacesApp` on the same Simulator:
   Open `Places/PlacesApp/PlacesApp.xcodeproj`, select the `PlacesApp` scheme,
   and press `Cmd+R`.

From there, tap any place in the list (or switch to the map) to jump straight
into Wikipedia's Places tab at that coordinate. Use `+` (`Cmd+N`) to open
Custom Location, where you can either search for an address via MapKit or
enter coordinates manually with a live map preview.

Notes on upstream Wikipedia builds:

- `Wikipedia.xcodeproj` ships with a Run Script phase that runs
  `swiftlint --fix` when SwiftLint is installed locally, which may reformat
  unrelated upstream files under `vendor/`; those edits can be safely
  discarded with `git checkout -- vendor`.
- Running `Wikipedia` tests (`Cmd+U`) installs upstream's `Test` build
  configuration (a stub test host). If you run `WikipediaUnitTests`, re-run
  the `Wikipedia` scheme (`Cmd+R`) afterward before testing deep links from
  `PlacesApp`.

To review only the changes made inside `wikipedia-ios`:

```bash
git --no-pager diff 8b2c181..HEAD -- vendor
```

## Architecture & Design Decisions

Rather than organizing Clean Architecture by folders inside a single target,
`PlacesKit` splits the codebase into three Swift Package targets so dependency
direction is enforced by the compiler:

```text
                 ┌────────────────────┐
                 │     PlacesApp      │  Composition Root, SwiftUI Views,
                 └─────────┬──────────┘  Design System, UIApplication bridge
             ┌─────────────┼──────────────┐
             ▼             ▼              ▼
  ┌────────────────────┐   │   ┌────────────────────┐
  │ PlacesPresentation │   │   │     PlacesData     │
  └─────────┬──────────┘   │   └─────────┬──────────┘
            │              ▼             │
            └──────▶┌──────────────┐◀────┘
                    │ PlacesDomain │  Entities, Coordinate Validation,
                    └──────────────┘  Typed Errors, Ports, Use Cases
```

`PlacesDomain` has no dependencies at all. It owns the core models, coordinate
validation rules, typed errors, protocol ports, and lightweight use cases.
`PlacesData` implements those ports for remote fetching, MapKit location
search, and Wikipedia deep-link construction. `PlacesPresentation` holds the
`@MainActor @Observable` ViewModels, state machines, formatting, and
accessibility descriptions.

Keeping `PlacesPresentation` completely free of SwiftUI and UIKit imports is a
deliberate choice: in a large production app undergoing incremental migration,
the same presentation and domain layers should be able to drive either a new
SwiftUI screen or an existing UIKit controller without rewriting business
logic. All wiring happens in `AppContainer` inside `PlacesApp`, with no global
singletons.

## Adaptive UI, Concurrency & Accessibility

### Adaptive UI

The interface was designed to feel native across form factors rather than
stretching a phone layout onto larger screens:

- On iPhone, users browse the fetched list directly or switch to an
  interactive map with a floating detail card.
- On iPad and regular widths, the app adapts into a master-detail split view
  with synchronized selection between the list and map.
- On iPhone Duo, the layout observes foldable hinge posture so columns and
  floating controls stay legible across fold transitions.
- Floating surfaces and prominent actions adopt iOS 26 Liquid Glass where
  available, falling back to standard materials on iOS 17.6–18.x and opaque
  high-contrast surfaces when Reduce Transparency or Increased Contrast is
  enabled.

### Swift 6 Concurrency & Reliability

Both `PlacesKit` and `PlacesApp` compile under Swift 6 strict concurrency
with zero `@unchecked Sendable` or `@preconcurrency` workarounds in production
code. Models crossing module boundaries are `Sendable` value types, ViewModels
stay isolated on `@MainActor`, and typed errors (`PlacesLoadError`,
`LocationSearchError`, `PlaceOpenError`) keep failure handling explicit from
the network layer up to the UI.

In practice, that prevents the race conditions that usually creep into
async screens. Network loads, pull-to-refresh, and debounced MapKit searches
use structured `async/await` with cooperative cancellation: typing a new
search query cancels the previous in-flight request, generation counters
ensure a slower earlier response can never overwrite newer state, and
reentrancy guards stop rapid taps from launching Wikipedia twice.

Data handling is equally defensive. Missing location names appear as "Unnamed
Location", malformed remote entries are skipped without breaking valid ones,
manual coordinate entry accepts both `.` and `,` decimal separators, and
tapping a place when the modified Wikipedia app is not installed presents a
clear recovery alert.

### Accessibility

Accessibility is built into the presentation and UI layers rather than added
at the end. For VoiceOver users, coordinates are read naturally as latitude
and longitude in degrees instead of raw punctuation, state changes such as
loaded results or validation errors are announced aloud, each row exposes
quick actions (open in Wikipedia, copy coordinates, or show on map), and
submitting an invalid coordinate form moves focus directly to the first field
that needs attention.

Layouts reflow up to `AX5` Dynamic Type without clipping, respect Reduce
Motion, Increase Contrast, and Reduce Transparency, maintain 44pt touch
targets, and support Voice Control alongside hardware keyboard shortcuts
(`Cmd+R`, `Cmd+N`, `Cmd+1`, `Cmd+2`).

## Modifying the Wikipedia App

Because `wikipedia-ios` is a large hybrid Objective-C and Swift codebase, the
modification is kept intentionally small. Rather than introducing a new
routing stack, it hooks directly into Wikipedia's existing `NSUserActivity`
deep-link pipeline across 7 files (+236 / -1 lines).

`PlacesApp` launches URLs in the form:

```text
wikipedia://places?lat=<degrees>&lon=<degrees>&name=<optional>
```

On the Wikipedia side, `NSUserActivity+WMFExtensions` parses and validates
`lat` and `lon` while preserving precedence for existing `WMFArticleURL` deep
links so nothing in the existing app regresses. Beyond basic URL parsing, the
change handles the lifecycle edge cases that appear in practice:

- Cold launch and warm resume both route into the Places tab reliably.
- First-launch onboarding is skipped or dismissed when a valid coordinate deep
  link arrives (`shouldSkipOnboarding` and
  `AppOnboardingCoordinator.dismissForDeepLink()`), so the user lands directly
  on the requested location.
- `PlacesViewController.showSpecifiedLocation(latitude:longitude:)` switches
  to map mode, clears active searches, suppresses automatic GPS recentering,
  and pans/zooms to the requested coordinates.

## Testing

Each layer is tested at the right level of isolation:

- `PlacesKit` (113 Swift Testing tests across Domain, Data, and Presentation):
  runs headlessly in milliseconds from the command line without booting a
  Simulator:
  ```bash
  swift test --package-path Places/Packages/PlacesKit
  ```
- `PlacesApp` (16 unit tests + 5 UI tests via `PlacesApp.xctestplan`):
  verifies `AppContainer` wiring, map region math, URL opening, and full UI
  flows. The UI tests launch with deterministic offline fixtures
  (`--uitesting`) and run `XCUIApplication.performAccessibilityAudit` across
  List, Map, Search, Custom Coordinates, and `AX5` Dynamic Type. Run via
  `Cmd+U` in `PlacesApp.xcodeproj`.
- `WikipediaUnitTests` (14 new Objective-C tests in
  `NSUserActivity_WMFExtensions_places_DeepLink_Test`): covers valid links,
  boundaries, encoding, `WMFArticleURL` precedence, and invalid coordinate
  inputs. Note that upstream Wikipedia's full unit test target expects the
  Simulator region to be set to `en-US`.

## Trade-offs & Scaling Path

A few boundaries were kept scoped to the assignment while keeping the
architecture ready to grow:

- Custom location persistence: custom entries open directly in Wikipedia
  instead of mutating the fetched feed or adding unnecessary local
  persistence. Supporting recent or favorite locations later means adding a
  `CustomPlacesRepository` port in `PlacesDomain` backed by storage in
  `PlacesData`.
- Network and caching at scale: `RemotePlacesRepository` currently bypasses
  the URL cache so manual refreshes and offline states always reflect the live
  network state for a small static feed. For larger or frequently changing
  endpoints, conditional `ETag` / `304 Not Modified` caching, request
  coalescing, or an offline store can be introduced inside `PlacesData` behind
  `PlacesRepository` without touching Domain or UI code.
- View target granularity: SwiftUI views remain in `PlacesApp` rather than a
  fourth `PlacesUI` package target to avoid premature modularization. Because
  views depend only on `PlacesPresentation`, extracting them into a reusable
  feature package for a multi-team app is a simple file move.
- Localization: user-facing copy is centralized and coordinate formatting and
  parsing are already locale-aware, keeping the project ready for String
  Catalogs.
