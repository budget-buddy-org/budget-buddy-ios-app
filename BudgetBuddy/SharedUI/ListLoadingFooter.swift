import SwiftUI

/// Centered progress indicator shown as the trailing row of a paginated `List` while the next
/// page loads. Shared by the Transactions and Categories lists so pagination reads identically
/// everywhere, and carries a VoiceOver label the bare spinner would otherwise lack.
struct ListLoadingFooter: View {
    var body: some View {
        HStack {
            Spacer()
            ProgressView()
            Spacer()
        }
        .accessibilityElement()
        .accessibilityLabel("Loading more")
    }
}
