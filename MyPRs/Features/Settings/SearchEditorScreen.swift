import MyPRsKit
import SwiftUI

struct SearchEditorScreen: View {
    let search: SavedSearch?
    @Binding var draft: SavedSearchDraft
    let load: SearchFilterPicker.Load
    let save: (SavedSearch) -> Void
    let back: () -> Void
    @State private var field: SearchFilterField?
    @State private var showsQuery = false

    var body: some View {
        if let field {
            SearchFilterPicker(field: field, selection: draft.filters, load: load, cancel: { self.field = nil }) {
                draft.filters = $0
                self.field = nil
            }.id(field)
        } else {
            PanelScreen(title: search == nil ? "New search" : "Edit search", back: back, isEditor: true) {
                Button("Save") {
                    guard let updated = draft.savedSearch(id: search?.id ?? UUID()) else { return }
                    save(updated)
                    back()
                }.keyboardShortcut(.defaultAction).disabled(!draft.canSave)
            } content: {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("Search source", selection: Binding(get: { draft.buildsFilters }, set: { draft.setBuilderMode($0) })) {
                        Text("Build filters").tag(true)
                        Text("GitHub link or search").tag(false)
                    }.pickerStyle(.segmented).labelsHidden()
                    HStack {
                        Text("Name")
                        TextField("Search name", text: $draft.name, prompt: Text("Team reviews"))
                            .labelsHidden().multilineTextAlignment(.trailing).textFieldStyle(.plain)
                    }.padding(.vertical, 6)
                    if draft.buildsFilters {
                        filterRows
                    } else {
                        TextField("GitHub link or search", text: $draft.linkOrQuery, axis: .vertical)
                            .lineLimit(3...6)
                        SavedSearchQueryPreview(input: draft.linkOrQuery, query: draft.query)
                    }
                    Toggle("Notify me about new pull requests", isOn: $draft.notifies)
                    if draft.buildsFilters, let query = draft.query {
                        DisclosureGroup("View GitHub query", isExpanded: $showsQuery) {
                            Text(query).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                        }
                    }
                }.padding(14)
            }
        }
    }

    private var filterRows: some View {
        let filters = draft.filters
        let states = ReviewSearchFilters.State.allCases.filter(filters.states.contains).map(\.label)
        let drafts = ReviewSearchFilters.DraftStatus.allCases.filter(filters.draftStatuses.contains).map(\.label)
        let authors = filters.authors.sorted().joined(separator: ", ")
        return VStack(spacing: 0) {
            row(.organization, filters.organization.isEmpty ? "Choose organization" : filters.organization)
            Divider()
            row(.repositories, filters.repositories.isEmpty ? "All repositories" : filters.repositories.sorted().joined(separator: ", "))
                .disabled(filters.organization.isEmpty)
            Divider()
            row(.authors, authors.isEmpty ? "Anyone" : (filters.excludesAuthors ? "Except " : "") + authors)
                .disabled(filters.organization.isEmpty)
            Divider()
            row(.state, (states + (drafts.count == 1 ? drafts : [])).joined(separator: ", "))
            Divider()
            if filters.reviews.isEmpty {
                Button { field = .review } label: { Label("Add review filter…", systemImage: "plus.circle") }
                    .buttonStyle(.borderless).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
            } else {
                row(.review, ReviewSearchFilters.Review.allCases.filter(filters.reviews.contains).map(\.label).joined(separator: ", "))
            }
        }
    }

    private func row(_ target: SearchFilterField, _ value: String) -> some View {
        Button { field = target } label: {
            HStack {
                Text(target.rawValue).fixedSize()
                Spacer()
                Text(value).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }.padding(.vertical, 8).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
