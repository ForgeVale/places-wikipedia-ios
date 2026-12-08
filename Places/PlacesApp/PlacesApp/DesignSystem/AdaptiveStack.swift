import SwiftUI

/// Switches automatically from an `HStack` to a `VStack` at Accessibility Dynamic Type sizes (`AX1`–`AX5`).
struct AdaptiveStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let horizontalAlignment: HorizontalAlignment
    private let verticalAlignment: VerticalAlignment
    private let spacing: CGFloat?
    private let forceVertical: Bool
    private let content: Content

    init(
        horizontalAlignment: HorizontalAlignment = .leading,
        verticalAlignment: VerticalAlignment = .center,
        spacing: CGFloat? = nil,
        forceVertical: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.horizontalAlignment = horizontalAlignment
        self.verticalAlignment = verticalAlignment
        self.spacing = spacing
        self.forceVertical = forceVertical
        self.content = content()
    }

    var body: some View {
        if forceVertical || dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: horizontalAlignment, spacing: spacing) {
                content
            }
        } else {
            HStack(alignment: verticalAlignment, spacing: spacing) {
                content
            }
        }
    }
}
