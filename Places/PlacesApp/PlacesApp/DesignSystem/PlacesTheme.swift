import CoreGraphics

/// Design-system layout tokens for spacing, corner radii, borders, shadows, and accessible hit targets.
nonisolated enum PlacesTheme {
    enum Spacing {
        static let xxSmall: CGFloat = 4
        static let xSmall: CGFloat = 8
        static let small: CGFloat = 12
        static let medium: CGFloat = 16
        static let large: CGFloat = 20
        static let xLarge: CGFloat = 24
    }

    enum Radius {
        static let small: CGFloat = 12
        static let medium: CGFloat = 16
        static let card: CGFloat = 24
    }

    enum HitTarget {
        static let minimum: CGFloat = 44
    }

    enum Border {
        static let hairline: CGFloat = 0.5
        static let highContrast: CGFloat = 1.5
    }

    struct ShadowStyle: Sendable {
        let opacity: Double
        let radius: CGFloat
        let yOffset: CGFloat
    }

    enum Shadow {
        static let standard = ShadowStyle(opacity: 0.12, radius: 12, yOffset: 4)
        static let highContrast = ShadowStyle(opacity: 0.18, radius: 10, yOffset: 4)
    }

    enum IconWell {
        static let baseSize: CGFloat = 36
    }

    enum SplitColumn {
        static let minimumWidth: CGFloat = 280
        static let idealWidth: CGFloat = 320
        static let maximumWidth: CGFloat = 400
    }
}
