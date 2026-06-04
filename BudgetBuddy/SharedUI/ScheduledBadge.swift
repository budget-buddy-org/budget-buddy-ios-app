import SwiftUI

/// Consistent indicator for a future-dated (scheduled) transaction, shared by the
/// Transactions list and the Dashboard's recent transactions so both read the same.
struct ScheduledBadge: View {
    var body: some View {
        Label("Scheduled", systemImage: "clock")
            .font(.caption)
            .foregroundStyle(.orange)
    }
}

#Preview {
    ScheduledBadge()
}
