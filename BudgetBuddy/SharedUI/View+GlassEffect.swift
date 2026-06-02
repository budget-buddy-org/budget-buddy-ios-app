import SwiftUI

extension View {
    /// Applies a Liquid Glass background on iOS/macOS 26+, falling back to a
    /// material on earlier OSes. The app's iOS floor is already 26; the fallback
    /// exists for the macOS target (currently < 26).
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 12) -> some View {
        if #available(iOS 26, macOS 26, *) {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }

    /// Capsule-shaped Liquid Glass background with a material fallback.
    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26, macOS 26, *) {
            glassEffect(.regular, in: .capsule)
        } else {
            background(.ultraThinMaterial, in: Capsule())
        }
    }
}
