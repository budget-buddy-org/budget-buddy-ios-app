import SwiftUI

struct LaunchScreenView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wallet.bifold")
                .font(.system(size: 42))
                .symbolRenderingMode(.hierarchical)

            ProgressView("Preparing Budget Buddy")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}

#Preview {
    LaunchScreenView()
}
