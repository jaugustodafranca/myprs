import Foundation

public struct ReviewSearchFilters: Codable, Hashable, Sendable {
    public enum State: String, Codable, CaseIterable, Sendable {
        case open, closed, merged

        var term: String {
            switch self {
            case .open: "is:open"
            case .closed: "(is:closed AND is:unmerged)"
            case .merged: "is:merged"
            }
        }
    }

    public enum DraftStatus: String, Codable, CaseIterable, Sendable {
        case nonDraft, draft
    }

    public enum Review: String, Codable, CaseIterable, Sendable {
        case unreviewed = "none", required, approved, changesRequested = "changes_requested"
    }

    public var organization = ""
    public var repositories: Set<String> = []
    public var authors: Set<String> = []
    public var excludesAuthors = false
    public var states: Set<State> = [.open]
    public var draftStatuses = Set(DraftStatus.allCases)
    public var reviews: Set<Review> = []

    public init() {}

    public mutating func selectOrganization(_ login: String) {
        guard login != organization else { return }
        organization = login
        repositories = []
        authors = []
        excludesAuthors = false
    }

    public var query: String? {
        guard !organization.isEmpty, !states.isEmpty, !draftStatuses.isEmpty else { return nil }
        let repos = repositories.sorted().map { "repo:\(organization)/\($0)" }
        var terms = ["is:pr", repos.isEmpty ? "org:\(organization)" : Self.alternatives(repos)]
        if !authors.isEmpty {
            let people = authors.sorted().map { "\(excludesAuthors ? "-" : "")author:\($0)" }
            terms.append(excludesAuthors ? people.joined(separator: " AND ") : Self.alternatives(people))
        }
        if states.count < State.allCases.count {
            terms.append(Self.alternatives(State.allCases.filter(states.contains).map(\.term)))
        }
        if draftStatuses.count == 1 {
            terms.append(draftStatuses.contains(.draft) ? "draft:true" : "draft:false")
        }
        if !reviews.isEmpty, reviews.count < Review.allCases.count {
            terms.append(Self.alternatives(Review.allCases.filter(reviews.contains).map { "review:\($0.rawValue)" }))
        }
        return terms.joined(separator: " AND ")
    }

    private static func alternatives(_ terms: [String]) -> String {
        terms.count == 1 ? terms[0] : "(" + terms.joined(separator: " OR ") + ")"
    }
}
