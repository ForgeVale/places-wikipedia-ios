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
    let onHingeStatusChange: (() -> Void)?

    @State private var posture: HingePosture = .flat

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content
                .onHingeChange { oldContext, newContext in
                    let newStatus = newContext.hinge?.status
                    posture = newStatus == .partiallyOpen ? .partiallyOpen : .flat
                    if oldContext.hinge?.status != newStatus {
                        onHingeStatusChange?()
                    }
                }
                .environment(\.hingePosture, posture)
        } else {
            content.environment(\.hingePosture, .flat)
        }
    }
}

extension View {
    func observeHingePosture(onHingeStatusChange: (() -> Void)? = nil) -> some View {
        modifier(HingePostureModifier(onHingeStatusChange: onHingeStatusChange))
    }
}
