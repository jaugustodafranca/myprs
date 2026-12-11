import MyPRsKit

protocol FilterOption: Hashable {
    var label: String { get }
}

extension ReviewSearchFilters.State: FilterOption {
    var label: String {
        switch self {
        case .open: "Open"
        case .closed: "Closed without merge"
        case .merged: "Merged"
        }
    }
}

extension ReviewSearchFilters.DraftStatus: FilterOption {
    var label: String { self == .draft ? "Draft" : "Non-draft" }
}

extension ReviewSearchFilters.Review: FilterOption {
    var label: String {
        switch self {
        case .unreviewed: "Unreviewed"
        case .required: "Review required"
        case .approved: "Approved"
        case .changesRequested: "Changes requested"
        }
    }
}
