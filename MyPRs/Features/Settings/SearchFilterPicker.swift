import MyPRsKit
import SwiftUI

struct SearchFilterPicker: View {
    typealias Load = (SearchFilterField, String, String?) async throws -> FilterCatalogPage

    let field: SearchFilterField
    @State private var selection: ReviewSearchFilters
    let load: Load
    let cancel: () -> Void
    let apply: (ReviewSearchFilters) -> Void

    @State private var organization: String
    @State private var choosingRepositories: Bool

    @State private var text = ""
    @State private var names: Set<String> = []
    @State private var attempt = 0
    @State private var loading = false
    @State private var failed = false
    @State private var catalogComplete = false

    init(field: SearchFilterField, selection: ReviewSearchFilters, load: @escaping Load,
         cancel: @escaping () -> Void, apply: @escaping (ReviewSearchFilters) -> Void) {
        self.field = field
        _selection = State(initialValue: selection)
        _organization = State(initialValue: selection.organization)
        _choosingRepositories = State(initialValue: !selection.repositories.isEmpty)
        self.load = load
        self.cancel = cancel
        self.apply = apply
    }

    var body: some View {
        PanelScreen(title: field.rawValue, back: cancel, isEditor: true) {
            Button("Done") {
                if field == .organization { selection.selectOrganization(organization) }
                if field == .repositories && !choosingRepositories { selection.repositories = [] }
                apply(selection)
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!valid)
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                if field.usesCatalog {
                    catalog
                } else if field == .state {
                    choices("State", ReviewSearchFilters.State.allCases, selection: $selection.states)
                    choices("Draft status", ReviewSearchFilters.DraftStatus.allCases, selection: $selection.draftStatuses)
                } else {
                    choices("Review status", ReviewSearchFilters.Review.allCases, selection: $selection.reviews)
                    if selection.reviews.isEmpty { Text("Any review status").foregroundStyle(.secondary) }
                }
            }
            .padding(14)
        }
        .task(id: catalogRequest) {
            if catalogRequest != nil && !catalogComplete { await refresh() }
        }
    }

    private var catalogRequest: Int? {
        guard field.usesCatalog, field != .repositories || choosingRepositories else { return nil }
        return attempt
    }

    private var valid: Bool {
        switch field {
        case .repositories: !choosingRepositories || !selection.repositories.isEmpty
        case .state: !selection.states.isEmpty && !selection.draftStatuses.isEmpty
        case .organization: !organization.isEmpty
        default: true
        }
    }

    private func choices<Option: FilterOption>(_ title: String, _ options: [Option], selection: Binding<Set<Option>>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.headline).padding(.bottom, 4)
            ForEach(options, id: \.self) { option in
                check(option.label, value: option, selection: selection)
            }
        }
    }

    @ViewBuilder private var catalog: some View {
        if field != .organization {
            HStack {
                Label(selection.organization, systemImage: "building.2")
                Spacer()
                Text(selectionSummary).foregroundStyle(.secondary)
            }
        }
        if field == .authors {
            Picker("Authors", selection: $selection.excludesAuthors) {
                Text("Include authors").tag(false)
                Text("Exclude authors").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
        }
        if field == .repositories {
            Picker("Scope", selection: $choosingRepositories) {
                Text("All repositories").tag(false)
                Text("Choose repositories").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
        }
        if field != .repositories || choosingRepositories { catalogOptions }
    }

    @ViewBuilder private var catalogOptions: some View {
        TextField("Search \(field.rawValue.lowercased())", text: $text)
        if field == .organization && !selection.organization.isEmpty && organization != selection.organization {
            Text("Changing organization clears repository and author selections.")
                .font(.caption).foregroundStyle(.secondary)
        }
        if field == .authors {
            Button("Any author") { selection.authors = [] }.disabled(selectedNames.isEmpty)
        }
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(visibleNames, id: \.self) { name in
                if field == .organization {
                    Button {
                        organization = name
                    } label: {
                        HStack {
                            Text(name)
                            Spacer()
                            if organization == name { Image(systemName: "checkmark") }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).padding(.vertical, 6)
                } else {
                    check(name, value: name, selection: field == .repositories ? $selection.repositories : $selection.authors)
                }
            }
        }
        if field == .authors && canAddLogin {
            Button("Add author \(text)") { selection.authors.insert(text); text = "" }
        }
        if loading { ProgressView().controlSize(.small) }
        if failed {
            HStack { Text("Couldn’t load \(field.rawValue.lowercased())."); Button("Retry") { attempt += 1 } }
        } else if visibleNames.isEmpty && !loading {
            Text("No matches").foregroundStyle(.secondary)
        }
    }

    private var selectionSummary: String {
        if field == .repositories && !choosingRepositories { return "All repositories" }
        if field == .authors && selectedNames.isEmpty { return "Anyone" }
        return "\(selectedNames.count) selected"
    }

    private var selectedNames: Set<String> {
        switch field {
        case .repositories: selection.repositories
        case .authors: selection.authors
        case .organization: selection.organization.isEmpty ? [] : [selection.organization]
        default: []
        }
    }

    private var visibleNames: [String] {
        names.union(selectedNames).filter { text.isEmpty || $0.localizedCaseInsensitiveContains(text) }.sorted()
    }

    private var canAddLogin: Bool {
        text.range(of: #"^[A-Za-z0-9][A-Za-z0-9_-]{0,38}$"#, options: .regularExpression) != nil &&
        !visibleNames.contains { $0.caseInsensitiveCompare(text) == .orderedSame }
    }

    private func check<Value: Hashable>(_ label: String, value: Value, selection: Binding<Set<Value>>) -> some View {
        Toggle(label, isOn: Binding {
            selection.wrappedValue.contains(value)
        } set: { checked in
            if checked { selection.wrappedValue.insert(value) } else { selection.wrappedValue.remove(value) }
        })
        .toggleStyle(.checkbox)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func refresh() async {
        loading = true
        failed = false
        var cursor: String?
        var visited: Set<String> = []
        do {
            repeat {
                let page = try await load(field, selection.organization, cursor)
                try Task.checkCancellation()
                names.formUnion(page.names)
                cursor = page.nextCursor
                if let cursor, !visited.insert(cursor).inserted { throw URLError(.cannotParseResponse) }
            } while cursor != nil
            catalogComplete = true
        } catch {
            guard !Task.isCancelled else { return }
            failed = true
        }
        loading = false
    }
}
