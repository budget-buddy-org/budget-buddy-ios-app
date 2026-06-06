import SwiftUI

public struct FeaturePlaceholderView<Actions: View>: View {
    public let title: String
    public let message: String
    @ViewBuilder public let actions: Actions

    public init(
        title: String,
        message: String,
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.title = title
        self.message = message
        self.actions = actions()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(title)
                    .font(.largeTitle.weight(.semibold))

                Text(message)
                    .foregroundStyle(.secondary)

                actions
            }
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .navigationTitle(title)
    }
}

#Preview("Without Actions") {
    FeaturePlaceholderView(title: "Coming Soon", message: "This feature is not yet available.")
}

#Preview("With Actions") {
    FeaturePlaceholderView(title: "Error", message: "Something went wrong.") {
        Button("Retry") {}
    }
}
