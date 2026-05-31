import SwiftUI

/// Categories have no stored color, so we derive a stable, repeatable color
/// from a category id (or fall back to gray for "Uncategorized").
enum CategoryColorPalette {
    /// A fixed palette that reads well in charts and is color-blind friendly-ish.
    static let colors: [Color] = [
        .blue, .green, .orange, .purple, .pink,
        .teal, .indigo, .red, .mint, .cyan,
        .yellow, .brown
    ]

    static let uncategorized: Color = .gray

    /// Stable color for a category id. The same id always maps to the same color.
    static func color(for categoryId: UUID?) -> Color {
        guard let categoryId else { return uncategorized }
        let hash = abs(categoryId.uuidString.hashValue)
        return colors[hash % colors.count]
    }
}
