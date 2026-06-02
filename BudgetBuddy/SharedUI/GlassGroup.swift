import SwiftUI

/// Groups Liquid Glass elements in a `GlassEffectContainer` on iOS/macOS 26+ so
/// they share a sampling region (glass cannot sample other glass). On earlier
/// OSes the content passes through unchanged.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26, macOS 26, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}
