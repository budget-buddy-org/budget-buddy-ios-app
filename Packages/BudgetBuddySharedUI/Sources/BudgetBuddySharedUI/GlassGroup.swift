import SwiftUI

/// Groups Liquid Glass elements in a `GlassEffectContainer` so they share a
/// sampling region (glass cannot sample other glass).
public struct GlassGroup<Content: View>: View {
    public var spacing: CGFloat
    @ViewBuilder public var content: Content

    public init(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        GlassEffectContainer(spacing: spacing) {
            content
        }
    }
}
