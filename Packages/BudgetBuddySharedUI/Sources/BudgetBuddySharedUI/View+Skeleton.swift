import SwiftUI

public extension View {
    /// Presents the view as a non-interactive loading skeleton.
    ///
    /// Combines the standard skeleton recipe used across the app: the content is
    /// redacted into placeholder shapes, an animated shimmer sweeps over it (see
    /// ``View/shimmering(isActive:)`` — automatically suppressed under **Reduce
    /// Motion**), hit-testing is disabled, and the whole thing is exposed to
    /// VoiceOver as a single "Loading …" element rather than a pile of redacted
    /// rows.
    ///
    /// Build the skeleton from the *real* loaded layout (fed representative sample
    /// data) so the redacted shapes line up with the eventual content and the
    /// transition from loading to data has no visible shift.
    ///
    /// ```swift
    /// LoadedLayout(sampleData)
    ///     .skeleton(label: "Loading dashboard")
    /// ```
    ///
    /// - Parameter label: VoiceOver label for the loading state, e.g.
    ///   `"Loading dashboard"`.
    func skeleton(label: LocalizedStringKey) -> some View {
        redacted(reason: .placeholder)
            .shimmering()
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.updatesFrequently)
    }
}
