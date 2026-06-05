import SwiftUI

/// Groups Liquid Glass elements in a `GlassEffectContainer` so they share a
/// sampling region (glass cannot sample other glass).
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        GlassEffectContainer(spacing: spacing) {
            content
        }
    }
}
