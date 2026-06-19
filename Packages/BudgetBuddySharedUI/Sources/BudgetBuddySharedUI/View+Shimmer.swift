import SwiftUI

public extension View {
    /// Applies an animated left-to-right shimmer over the view's content.
    ///
    /// Designed to sit on top of `.redacted(reason: .placeholder)` skeletons so
    /// loading states feel alive rather than static. The sweep is purely
    /// decorative: when the system **Reduce Motion** setting is enabled it is
    /// suppressed automatically, leaving the static redacted placeholder in place.
    ///
    /// ```swift
    /// SkeletonRows()
    ///     .redacted(reason: .placeholder)
    ///     .shimmering()
    /// ```
    ///
    /// - Parameter isActive: When `false`, the view is returned unchanged so the
    ///   modifier can be toggled with a view state without restructuring the tree.
    func shimmering(isActive: Bool = true) -> some View {
        modifier(ShimmerModifier(isActive: isActive))
    }
}

/// Sweeps a soft highlight across the masked content on a continuous loop.
///
/// The effect is implemented as an animated `LinearGradient` mask: the content's
/// opacity rises and falls as a bright band travels across it, which reads as a
/// shimmer over redacted placeholder shapes without introducing extra chrome.
private struct ShimmerModifier: ViewModifier {
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -bandWidth

    /// Fraction of the view width covered by the highlight band. A narrow band
    /// reads as a travelling sweep rather than a wide pulse.
    private static let bandWidth: CGFloat = 0.35

    func body(content: Content) -> some View {
        if isActive && !reduceMotion {
            content
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.2), location: 0),
                            .init(color: .black, location: 0.5),
                            .init(color: .black.opacity(0.2), location: 1),
                        ],
                        startPoint: UnitPoint(x: phase, y: 0.5),
                        endPoint: UnitPoint(x: phase + Self.bandWidth, y: 0.5)
                    )
                    // Use value-based animation rather than withAnimation so the
                    // repeatForever transaction stays scoped to this gradient and
                    // cannot leak into sibling view insertions (which would cause
                    // newly-shown content to blink indefinitely).
                    .animation(.linear(duration: 1.25).repeatForever(autoreverses: false), value: phase)
                )
                .onAppear { phase = 1 }
                .onDisappear {
                    // Reset so a re-appearance (scene return, navigation back)
                    // restarts the sweep cleanly instead of resuming mid-band.
                    // Disable animations so .animation(_:value:) on the gradient
                    // does not fire a pointless repeatForever cycle on teardown.
                    var t = Transaction()
                    t.disablesAnimations = true
                    withTransaction(t) { phase = -Self.bandWidth }
                }
        } else {
            content
        }
    }
}
