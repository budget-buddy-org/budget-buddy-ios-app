import SwiftUI

/// Consistent indicator for a future-dated (scheduled) transaction, shared by the
/// Transactions list and the Dashboard's recent transactions so both read the same.
public struct ScheduledBadge: View {
    public init() {}

    public var body: some View {
        Label("Scheduled", systemImage: "clock")
            .font(.caption)
            .foregroundStyle(.orange)
    }
}

#Preview {
    ScheduledBadge()
}
