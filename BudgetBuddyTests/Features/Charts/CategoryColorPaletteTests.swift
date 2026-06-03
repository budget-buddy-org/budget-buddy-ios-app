import SwiftUI
import Testing
@testable import BudgetBuddy

@Suite("CategoryColorPalette")
struct CategoryColorPaletteTests {

    @Test("nil category ID returns the uncategorized (gray) color")
    func nilIdReturnsGray() {
        #expect(CategoryColorPalette.color(for: nil) == CategoryColorPalette.uncategorized)
    }

    @Test("the same UUID always maps to the same color")
    func deterministicMapping() {
        let id = UUID(uuidString: "12345678-1234-1234-1234-123456789012")!
        let first = CategoryColorPalette.color(for: id)
        let second = CategoryColorPalette.color(for: id)
        #expect(first == second)
    }

    @Test("the resolved color is always one of the palette entries")
    func colorIsFromPalette() {
        let id = UUID(uuidString: "AABBCCDD-AABB-CCDD-AABB-AABBCCDDEEFF")!
        let color = CategoryColorPalette.color(for: id)
        #expect(CategoryColorPalette.colors.contains(color))
    }

    @Test("the palette contains exactly 12 colors")
    func paletteSize() {
        #expect(CategoryColorPalette.colors.count == 12)
    }

    @Test("distinct UUIDs produce more than one unique color across a large sample")
    func differentIdsDifferentColors() {
        let colors = (0..<30).map { _ in CategoryColorPalette.color(for: UUID()) }
        let uniqueCount = Set(colors.map { "\($0)" }).count
        #expect(uniqueCount > 1)
    }
}
