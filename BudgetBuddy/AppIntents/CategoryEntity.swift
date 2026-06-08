import AppIntents
import BudgetBuddyContracts
import FactoryKit
import Foundation

struct CategoryEntity: AppEntity, Identifiable, Equatable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static var defaultQuery = CategoryEntityQuery()

    let id: UUID

    @Property(title: "Name")
    var name: String

    init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }

    init(_ category: BudgetBuddyContracts.Category) {
        self.init(id: category.id, name: category.name)
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }

    static func == (lhs: CategoryEntity, rhs: CategoryEntity) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name
    }
}

struct CategoryEntityQuery: EntityStringQuery {
    func entities(for identifiers: [CategoryEntity.ID]) async throws -> [CategoryEntity] {
        let allCategories = try await IntentCategoryLoader.entities()
        let ids = Set(identifiers)
        return allCategories.filter { ids.contains($0.id) }
    }

    func suggestedEntities() async throws -> [CategoryEntity] {
        try await IntentCategoryLoader.entities()
    }

    func entities(matching string: String) async throws -> [CategoryEntity] {
        let needle = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return try await suggestedEntities() }

        let foldedNeedle = needle.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        return try await IntentCategoryLoader.entities().filter {
            $0.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
                .contains(foldedNeedle)
        }
    }
}
