import SwiftUI

/// Read by the initial values that `render-panel.sh` patches into `MenuContentView` and `PanelScreen`.
enum PanelPreviewState {
    static var tab = PanelTab.open
    static var collapseGroups = false
    static var hoveredNumber: Int? = nil
    /// The panel grows to 60% of the screen height, then scrolls. A fixed, tall screen shows the sample lists in full on every machine.
    static var screenHeight: CGFloat = 1600
}

@main
enum PanelPreview {
    static func main() {
        MainActor.assumeIsolated { runOffscreen(renderPanels) }
    }

    @MainActor
    private static func renderPanels() async throws {
        let writer = try SnapshotWriter.fromCommandLine()
        let width = PanelSize.width

        let searchDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("myprs-preview-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: searchDirectory) }
        let store = makeSearchStore(in: searchDirectory)

        if CommandLine.arguments.contains("--search-filters") {
            var filters = ReviewSearchFilters()
            filters.organization = "acme"
            filters.repositories = ["storefront", "storefront-design-system"]
            filters.states = [.open, .closed]
            filters.draftStatuses = [.nonDraft]
            var draft = SavedSearchDraft(name: "Storefront reviews")
            draft.filters = filters
            let load: SearchFilterPicker.Load = { field, _, _ in
                let names: [String]
                switch field {
                case .organization: names = ["acme", "northwind"]
                case .repositories: names = ["storefront", "storefront-api", "storefront-design-system", "storefront-web"]
                case .authors: names = ["alee", "jdoe"]
                default: names = []
                }
                return FilterCatalogPage(names: names, nextCursor: nil)
            }
            try await writer.write(SearchEditorScreen(search: nil, draft: .constant(draft), load: load, save: { _ in }, back: {}),
                                   named: "editor", width: width)
            for field: SearchFilterField in [.organization, .repositories, .authors, .state, .review] {
                let picker = SearchFilterPicker(field: field, selection: filters, load: load, cancel: {}, apply: { _ in })
                try await writer.write(picker, named: "filter-" + field.rawValue, width: width)
            }
            return
        }

        if CommandLine.arguments.dropFirst(2).contains("--failed-checks") {
            let checks = await makeMonitor(openPullRequests: SampleData.checkFailureExamples, searchStore: store)
            try await writer.write(panel(of: checks), named: "panel-failed-checks", width: width)
            for example in SampleData.checkFailureExamples {
                if let failures = example.failedChecks {
                    try await writer.write(FailedChecksView(failures: failures), named: "failed-checks-\(failures.count)", width: FailedChecksView.width)
                }
            }
            return
        }

        let open = await makeMonitor(openPullRequests: SampleData.openPullRequests, searchStore: store)
        try await writer.write(panel(of: open, tab: .open), named: "panel-open", width: width)
        try await writer.write(panel(of: open, tab: .recent), named: "panel-recent", width: width)
        try await writer.write(panel(of: open, tab: .review), named: "panel-review", width: width)
        try await writer.write(panel(of: open, showingSettings: true), named: "panel-settings", width: width)

        PanelPreviewState.collapseGroups = true
        try await writer.write(panel(of: open, tab: .open), named: "panel-open-collapsed", width: width)
        try await writer.write(panel(of: open, tab: .recent), named: "panel-recent-collapsed", width: width)
        PanelPreviewState.collapseGroups = false

        PanelPreviewState.screenHeight = 900
        PanelPreviewState.hoveredNumber = 441
        try await writer.write(panel(of: open, tab: .open), named: "panel-open-scroll-hover", width: width)
        PanelPreviewState.hoveredNumber = 481
        try await writer.write(panel(of: open, tab: .recent), named: "panel-recent-scroll-hover", width: width)
        PanelPreviewState.hoveredNumber = nil
        PanelPreviewState.screenHeight = 1600

        let empty = await makeMonitor(openPullRequests: [], searchStore: store)
        try await writer.write(panel(of: empty), named: "panel-open-empty", width: width)

        let signedOut = await makeMonitor(openPullRequests: [], searchStore: store)
        signedOut.isSignedIn = false
        try await writer.write(panel(of: signedOut), named: "panel-signed-out", width: width)
    }

    @MainActor
    private static func panel(of monitor: PullRequestMonitor, tab: PanelTab = .open, showingSettings: Bool = false) -> some View {
        PanelPreviewState.tab = tab
        let navigation = PanelNavigation()
        if showingSettings { navigation.showSettings() }
        return MenuContentView(monitor: monitor, updater: Updater(), navigation: navigation)
            .overlay(alignment: .topTrailing) {
                // Offscreen snapshots omit the system scroller; this represents its visible footprint.
                if PanelPreviewState.hoveredNumber != nil {
                    Capsule()
                        .fill(Color.secondary.opacity(0.6))
                        .frame(width: 10, height: 180)
                        .padding(.trailing, 3)
                        .padding(.top, 94)
                        .allowsHitTesting(false)
                }
            }
    }

    @MainActor
    private static func makeMonitor(openPullRequests: [PullRequest], searchStore: SavedSearchStore) async -> PullRequestMonitor {
        let recent = RecentPullRequests { _ in
            ClosedPullRequestPage(pullRequests: SampleData.closedPullRequests, endCursor: nil, hasNextPage: false)
        }
        await recent.loadIfNeeded()
        return PullRequestMonitor(
            snapshot: SampleData.snapshot(of: openPullRequests),
            recent: recent,
            savedSearches: SavedSearches(store: searchStore)
        )
    }

    private static func makeSearchStore(in directory: URL) -> SavedSearchStore {
        let store = SavedSearchStore(directory: directory)
        store.saveSearches(SampleData.savedSearches)
        SampleData.searchSnapshots.forEach(store.saveSnapshot)
        return store
    }
}
