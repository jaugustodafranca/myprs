import Foundation
import MyPRsKit
@testable import MyPRs
import Testing

@Suite struct SavedSearchDraftTests {
    @Test func needsANameAndAUsableSearch() {
        #expect(!SavedSearchDraft(name: "", linkOrQuery: "is:pr").canSave)
        #expect(!SavedSearchDraft(name: "Team", linkOrQuery: "https://github.com/acme/web/pulls").canSave)
        #expect(SavedSearchDraft(name: "Team", linkOrQuery: "is:pr").canSave)
    }

    @Test func savesTheParsedQueryAndTrimmedName() {
        let id = UUID()
        let draft = SavedSearchDraft(name: "  Team ", linkOrQuery: "https://github.com/acme/web/pulls?q=is%3Aopen", notifies: true)
        #expect(draft.savedSearch(id: id) == SavedSearch(id: id, name: "Team", query: "is:pr AND is:open AND repo:acme/web", notifies: true))
    }

    @Test func editingStartsFromTheSavedSearch() {
        let search = SavedSearch(name: "Mine", query: "is:pr author:@me", notifies: true)
        #expect(SavedSearchDraft(search) == SavedSearchDraft(name: "Mine", linkOrQuery: "is:pr author:@me", notifies: true))
    }

    @Test func legacyRecordKeepsItsIdentityAndManualQuery() throws {
        let data = Data(#"{"id":"3E9180A5-A22F-4CBB-8C77-25EA682A7AE1","name":"Legacy","query":"is:pr AND (label:bug OR label:urgent)","notifies":true}"#.utf8)
        let legacy = try JSONDecoder().decode(SavedSearch.self, from: data)
        let draft = SavedSearchDraft(legacy)
        #expect(!draft.buildsFilters)
        #expect(draft.savedSearch(id: legacy.id) == legacy)
    }

    @Test func combinesMultipleStatesAndReviewsIndependentlyOfDraftStatus() throws {
        var draft = SavedSearchDraft(name: "Team")
        draft.filters.selectOrganization("acme")
        draft.filters.repositories = ["web", "api"]
        draft.filters.authors = ["jdoe", "alee"]
        draft.filters.excludesAuthors = true
        draft.filters.states = [.open, .closed]
        draft.filters.draftStatuses = [.nonDraft]
        draft.filters.reviews = [.approved, .required]
        let expected = "is:pr AND (repo:acme/api OR repo:acme/web) AND -author:alee AND -author:jdoe AND (is:open OR (is:closed AND is:unmerged)) AND draft:false AND (review:required OR review:approved)"
        #expect(draft.query == expected)
        let saved = try #require(draft.savedSearch())
        let restored = try JSONDecoder().decode(SavedSearch.self, from: JSONEncoder().encode(saved))
        #expect(SavedSearchDraft(restored).filters == draft.filters)
        #expect(SavedSearchDraft(restored).savedSearch(id: saved.id) == saved)
    }

    @Test func switchingModesRefreshesGeneratedTextAndPreservesManualEdits() {
        var draft = SavedSearchDraft(name: "Team")
        draft.filters.selectOrganization("acme")
        draft.setBuilderMode(false)
        #expect(draft.linkOrQuery == "is:pr AND org:acme AND is:open")
        draft.setBuilderMode(true)
        draft.filters.states = [.merged]
        draft.setBuilderMode(false)
        #expect(draft.linkOrQuery == "is:pr AND org:acme AND is:merged")
        draft.linkOrQuery = "is:pr label:urgent"
        draft.setBuilderMode(true)
        draft.setBuilderMode(false)
        #expect(draft.savedSearch()?.query == "is:pr label:urgent")
        #expect(draft.savedSearch()?.filters == nil)
    }

    @Test func replacingTheOrganizationClearsOnlyScopedFilters() {
        var filters = ReviewSearchFilters()
        filters.selectOrganization("acme")
        filters.authors = ["alee", "jdoe"]
        filters.repositories = ["web"]
        filters.selectOrganization("acme")
        #expect(filters.query == "is:pr AND repo:acme/web AND (author:alee OR author:jdoe) AND is:open")
        filters.states = Set(ReviewSearchFilters.State.allCases)
        filters.draftStatuses = [.draft]
        filters.excludesAuthors = true
        filters.selectOrganization("northwind")
        #expect(!filters.excludesAuthors)
        #expect(filters.query == "is:pr AND org:northwind AND draft:true")
        filters.states = []
        #expect(filters.query == nil)
        filters.states = [.merged]
        filters.draftStatuses = []
        #expect(filters.query == nil)
    }
}
