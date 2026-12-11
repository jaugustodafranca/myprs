import Foundation

enum SearchFilterField: String, Identifiable {
    case organization = "Organization"
    case repositories = "Repositories"
    case authors = "Authors"
    case state = "PR state"
    case review = "Review"

    var id: Self { self }
    var usesCatalog: Bool { self == .organization || self == .repositories || self == .authors }
}

struct FilterCatalogPage {
    let names: [String]
    let nextCursor: String?
}
