import AcronymCore
import SwiftUI

struct AcronymListView: View {
    @ObservedObject var model: AcronymsModel
    @State private var idsToDelete: Set<String> = []

    var body: some View {
        ScrollViewReader { proxy in
            List(model.visibleEntries, selection: $model.selection) { entry in
                AcronymRow(entry: entry)
            }
            .onChange(of: model.selection) { selection in
                if selection.count == 1, let id = selection.first { proxy.scrollTo(id) }
            }
        }
        .contextMenu(forSelectionType: String.self) { ids in
            if ids.count == 1 { Button("Edit…") { edit(ids) } }
            if !ids.isEmpty { Button("Delete…", role: .destructive) { idsToDelete = ids } }
        } primaryAction: { ids in
            edit(ids)
        }
        .onDeleteCommand { idsToDelete = model.selection }
        .overlay { if model.visibleEntries.isEmpty { emptyState } }
        .searchable(text: $model.search, prompt: "Search your acronyms")
        .toolbar {
            ToolbarItemGroup {
                Button { idsToDelete = model.selection } label: { Label("Delete", systemImage: "trash") }
                    .disabled(model.selection.isEmpty)
                    .help("Delete the selected acronyms")
                Button { edit(model.selection) } label: { Label("Edit", systemImage: "pencil") }
                    .disabled(model.selection.count != 1)
                    .help("Edit the selected acronym")
                Button { model.isImporting = true } label: { Label("Import", systemImage: "square.and.arrow.down") }
                    .help("Import acronyms from a JSON file")
                Button { model.editing = .new } label: { Label("Add", systemImage: "plus") }
                    .help("Add an acronym")
            }
        }
        .sheet(item: $model.editing) { editing in
            AcronymEditor(model: model, editing: editing)
        }
        .fileImporter(isPresented: $model.isImporting, allowedContentTypes: [.json]) {
            model.importFile($0)
        }
        .confirmationDialog(
            idsToDelete.count == 1 ? "Delete this acronym?" : "Delete \(idsToDelete.count) acronyms?",
            isPresented: Binding(get: { !idsToDelete.isEmpty }, set: { if !$0 { idsToDelete = [] } }),
            presenting: idsToDelete
        ) { ids in
            Button("Delete", role: .destructive) { model.delete(ids) }
        } message: { _ in
            Text("You can't undo this.")
        }
        .alert(
            model.message?.title ?? "",
            isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } }),
            presenting: model.message
        ) { _ in
            Button("OK") {}
        } message: {
            Text($0.text)
        }
        .frame(minWidth: 480, minHeight: 300)
    }

    private func edit(_ ids: Set<String>) {
        guard ids.count == 1, let entry = model.entries.first(where: { ids.contains($0.id) }) else { return }
        model.editing = .existing(entry)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            if model.entries.isEmpty {
                Text("No acronyms of your own yet").font(.title3.bold())
                Text("The built-in ones are already in Spotlight.\nAdd the ones that only your team uses.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Import…") { model.isImporting = true }
                    Button("Add Acronym…") { model.editing = .new }.buttonStyle(.borderedProminent)
                }
            } else {
                Text("No results for “\(model.search)”").foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}

private struct AcronymRow: View {
    let entry: Acronym

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(entry.acronym).bold()
                Text(entry.expansion)
            }
            if let description = entry.description {
                Text(description).font(.callout).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}
