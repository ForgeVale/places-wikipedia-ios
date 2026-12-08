import SwiftUI

private struct SurfaceAppearance {
    let reduceTransparency: Bool
    let contrast: ColorSchemeContrast

    var prefersSolidFallback: Bool {
        reduceTransparency || contrast == .increased
    }

    var allowsLiquidGlass: Bool {
        !prefersSolidFallback
    }
}

/// Applies a 3-tier adaptive floating surface:
/// 1. Liquid Glass on iOS 26+ under standard transparency and contrast.
/// 2. Regular material on iOS 17.6–18.x under standard transparency and contrast.
/// 3. High-contrast opaque fallback whenever Reduce Transparency or Increased Contrast is active.
private struct AdaptiveFloatingSurfaceModifier<SurfaceShape: InsettableShape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    let shape: SurfaceShape
    let interactive: Bool

    private var appearance: SurfaceAppearance {
        SurfaceAppearance(reduceTransparency: reduceTransparency, contrast: colorSchemeContrast)
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), appearance.allowsLiquidGlass {
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else if appearance.prefersSolidFallback {
            fallbackSurface(
                content: content,
                fill: Color.surfaceSolidFallback,
                borderWidth: PlacesTheme.Border.highContrast,
                shadow: PlacesTheme.Shadow.highContrast
            )
        } else {
            fallbackSurface(
                content: content,
                fill: .regularMaterial,
                borderWidth: PlacesTheme.Border.hairline,
                shadow: PlacesTheme.Shadow.standard
            )
        }
    }

    private func fallbackSurface<Fill: ShapeStyle>(
        content: Content,
        fill: Fill,
        borderWidth: CGFloat,
        shadow: PlacesTheme.ShadowStyle
    ) -> some View {
        content
            .background(fill, in: shape)
            .overlay {
                shape.strokeBorder(Color.hairlineBorder, lineWidth: borderWidth)
            }
            .shadow(color: .black.opacity(shadow.opacity), radius: shadow.radius, y: shadow.yOffset)
    }
}

/// Applies prominent CTA button styling with WCAG-compliant fill across Liquid Glass, Material, and High-Contrast tiers.
private struct AdaptiveProminentButtonStyleModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    private var appearance: SurfaceAppearance {
        SurfaceAppearance(reduceTransparency: reduceTransparency, contrast: colorSchemeContrast)
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), appearance.allowsLiquidGlass {
            content
                .buttonStyle(.glassProminent)
                .tint(.prominentActionFill)
        } else {
            content
                .buttonStyle(.borderedProminent)
                .tint(.prominentActionFill)
        }
    }
}

/// Applies secondary floating glass button styling with graceful pre-iOS 26 and high-contrast degradation.
private struct AdaptiveGlassButtonStyleModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    private var appearance: SurfaceAppearance {
        SurfaceAppearance(reduceTransparency: reduceTransparency, contrast: colorSchemeContrast)
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), appearance.allowsLiquidGlass {
            content.buttonStyle(.glass)
        } else if appearance.prefersSolidFallback {
            fallbackCapsuleButton(
                content: content,
                fill: Color.surfaceSolidFallback,
                borderWidth: PlacesTheme.Border.highContrast,
                shadow: PlacesTheme.Shadow.highContrast
            )
        } else {
            fallbackCapsuleButton(
                content: content,
                fill: .regularMaterial,
                borderWidth: PlacesTheme.Border.hairline,
                shadow: PlacesTheme.Shadow.standard
            )
        }
    }

    private func fallbackCapsuleButton<Fill: ShapeStyle>(
        content: Content,
        fill: Fill,
        borderWidth: CGFloat,
        shadow: PlacesTheme.ShadowStyle
    ) -> some View {
        content
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .background(fill, in: Capsule())
            .overlay {
                Capsule().strokeBorder(Color.hairlineBorder, lineWidth: borderWidth)
            }
            .clipShape(Capsule())
            .shadow(color: .black.opacity(shadow.opacity), radius: shadow.radius, y: shadow.yOffset)
    }
}

/// Groups floating glass controls inside a `GlassEffectContainer` on iOS 26+ when transparency is enabled.
struct AdaptiveGlassGroup<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    private let spacing: CGFloat?
    private let content: Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    private var appearance: SurfaceAppearance {
        SurfaceAppearance(reduceTransparency: reduceTransparency, contrast: colorSchemeContrast)
    }

    var body: some View {
        if #available(iOS 26.0, *), appearance.allowsLiquidGlass {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

private struct AdaptiveGlassEffectIDModifier<ID: Hashable & Sendable>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    let id: ID
    let namespace: Namespace.ID

    private var appearance: SurfaceAppearance {
        SurfaceAppearance(reduceTransparency: reduceTransparency, contrast: colorSchemeContrast)
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), appearance.allowsLiquidGlass {
            content.glassEffectID(id, in: namespace)
        } else {
            content
        }
    }
}

extension View {
    func adaptiveFloatingSurface<SurfaceShape: InsettableShape>(
        in shape: SurfaceShape,
        interactive: Bool = false
    ) -> some View {
        modifier(AdaptiveFloatingSurfaceModifier(shape: shape, interactive: interactive))
    }

    func adaptiveProminentButtonStyle() -> some View {
        modifier(AdaptiveProminentButtonStyleModifier())
    }

    func adaptiveGlassButtonStyle() -> some View {
        modifier(AdaptiveGlassButtonStyleModifier())
    }

    func adaptiveGlassEffectID<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        modifier(AdaptiveGlassEffectIDModifier(id: id, namespace: namespace))
    }
}
