import SwiftUI

/// Simplified foldable-device posture exposed via SwiftUI Environment.
nonisolated enum HingePosture: Equatable, Sendable {
    case flat
    case partiallyOpen
}

extension EnvironmentValues {
    @Entry var hingePosture: HingePosture = .flat
}

private struct HingePostureModifier: ViewModifier {
    @State private var posture: HingePosture = .flat

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content
                .onHingeChange { _, newContext in
                    posture = newContext.hinge?.status == .partiallyOpen ? .partiallyOpen : .flat
                }
                .environment(\.hingePosture, posture)
        } else {
            content.environment(\.hingePosture, .flat)
        }
    }
}

extension View {
    func observeHingePosture() -> some View {
        modifier(HingePostureModifier())
    }
}
