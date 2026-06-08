import SwiftUI

/// A leading "dismiss" toolbar item for modally-presented sheets. On iOS it renders the compact
/// `xmark` glass button; on other platforms it falls back to a textual "Cancel". Sits in
/// `.cancellationAction` so the system places it correctly, and carries a "Cancel" accessibility
/// label so VoiceOver announces it consistently regardless of platform.
///
/// Shared so every dialog dismisses with the same affordance (see the transaction editor, filters,
/// category editor, and currency picker).
@ToolbarContentBuilder
func cancelToolbarItem(action: @escaping () -> Void) -> some ToolbarContent {
    ToolbarItem(placement: .cancellationAction) {
        Button(action: action) {
#if os(iOS)
            Image(systemName: "xmark")
#else
            Text("Cancel")
#endif
        }
        .accessibilityLabel("Cancel")
    }
}
