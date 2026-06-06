import SwiftUI

public extension View {
    /// The app's standard list styling for content screens.
    ///
    /// Uses `.insetGrouped` on iOS/iPadOS for rounded, grouped-card sections that
    /// read as native and pair well with Liquid Glass. Falls back to `.inset` on
    /// macOS, where `.insetGrouped` is unavailable.
    func appListStyle() -> some View {
        #if os(iOS)
        listStyle(.insetGrouped)
        #else
        listStyle(.inset)
        #endif
    }
}
