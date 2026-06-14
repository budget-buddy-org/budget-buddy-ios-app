import SwiftData

@Model
final class ChartCardConfig {
    @Attribute(.unique) var typeRaw: String
    var isVisible: Bool
    var sizeRaw: String
    var sortOrder: Int

    init(type: ChartType, isVisible: Bool, size: ChartSize, sortOrder: Int) {
        self.typeRaw = type.rawValue
        self.isVisible = isVisible
        self.sizeRaw = size.rawValue
        self.sortOrder = sortOrder
    }

    var type: ChartType { ChartType(rawValue: typeRaw) ?? .spendingByCategory }
    var size: ChartSize { ChartSize(rawValue: sizeRaw) ?? .medium }
}
