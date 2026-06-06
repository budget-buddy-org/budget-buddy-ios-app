import SwiftUI

public extension View {
    /// Applies a rounded-rect Liquid Glass background.
    func glassCard(cornerRadius: CGFloat = 12) -> some View {
        glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }

    /// Capsule-shaped Liquid Glass background.
    func glassCapsule() -> some View {
        glassEffect(.regular, in: .capsule)
    }
}
