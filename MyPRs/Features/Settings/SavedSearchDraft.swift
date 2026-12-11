import Foundation
import MyPRsKit

/// What the search editor holds while the user types.
struct SavedSearchDraft: Equatable {
    var name: String
    var linkOrQuery: String
    var notifies: Bool

    var filters = ReviewSearchFilters()
    private var generatedManualQuery: String?
    var buildsFilters: Bool

    init(name: String = "", linkOrQuery: String = "", notifies: Bool = false) {
        buildsFilters = linkOrQuery.isEmpty
        self.name = name
        self.linkOrQuery = linkOrQuery
        self.notifies = notifies
    }

    init(_ search: SavedSearch) {
        self.init(name: search.name, linkOrQuery: search.query, notifies: search.notifies)
        buildsFilters = search.filters != nil
        filters = search.filters ?? ReviewSearchFilters()
        generatedManualQuery = search.filters == nil ? nil : search.query
    }

    var query: String? { buildsFilters ? filters.query : SavedSearchLink.query(from: linkOrQuery) }

    mutating func setBuilderMode(_ enabled: Bool) {
        if !enabled, buildsFilters, linkOrQuery.isEmpty || linkOrQuery == generatedManualQuery, let query = filters.query {
            generatedManualQuery = query
            linkOrQuery = query
        }
        buildsFilters = enabled
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var canSave: Bool { !trimmedName.isEmpty && query != nil }

    func savedSearch(id: UUID = UUID()) -> SavedSearch? {
        guard canSave, let query else { return nil }
        return SavedSearch(id: id, name: trimmedName, query: query, notifies: notifies, filters: buildsFilters ? filters : nil)
    }
}
