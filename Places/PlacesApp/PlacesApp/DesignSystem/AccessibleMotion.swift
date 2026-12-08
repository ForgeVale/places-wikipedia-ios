import Foundation
import SwiftUI

/// Reduce-Motion-aware animation helpers and skeleton shimmer treatment.
enum AccessibleMotion {
    enum Duration {
        static let crossFade: TimeInterval = 0.2
        static let angledMapCamera: TimeInterval = 0.25
        static let spring: TimeInterval = 0.28
        static let mapCamera: TimeInterval = 0.35
        static let shimmerCycle: TimeInterval = 1.05
    }

    fileprivate enum Shimmer {
        static let dimmedOpacity: Double = 0.35
        static let staticOpacity: Double = 0.55
        static let brightOpacity: Double = 0.72
    }

    static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }

    static func spring(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: Duration.spring)
    }

    static func crossFade(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: Duration.crossFade)
    }

    static func mapCamera(reduceMotion: Bool, hingePosture: HingePosture) -> Animation? {
        guard !reduceMotion else {
            return nil
        }
        return hingePosture == .partiallyOpen
            ? .easeInOut(duration: Duration.angledMapCamera)
            : .snappy(duration: Duration.mapCamera)
    }
}

private struct AccessibleShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isActive: Bool

    @State private var isDimmed = false

    private var shouldAnimate: Bool {
        isActive && !reduceMotion
    }

    private var resolvedOpacity: Double {
        guard isActive else {
            return 1
        }
        if reduceMotion {
            return AccessibleMotion.Shimmer.staticOpacity
        }
        return isDimmed
            ? AccessibleMotion.Shimmer.dimmedOpacity
            : AccessibleMotion.Shimmer.brightOpacity
    }

    private var shimmerAnimation: Animation? {
        guard shouldAnimate else {
            return nil
        }
        return .easeInOut(duration: AccessibleMotion.Duration.shimmerCycle)
            .repeatForever(autoreverses: true)
    }

    func body(content: Content) -> some View {
        content
            .opacity(resolvedOpacity)
            .animation(shimmerAnimation, value: isDimmed)
            .onAppear {
                isDimmed = shouldAnimate
            }
            .onChange(of: shouldAnimate) { _, newValue in
                isDimmed = newValue
            }
    }
}

extension View {
    func accessibleShimmer(isActive: Bool = true) -> some View {
        modifier(AccessibleShimmerModifier(isActive: isActive))
    }
}
