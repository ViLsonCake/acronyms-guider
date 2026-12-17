import AcronymCore
import SwiftUI

/// The form for adding or editing one acronym.
struct AcronymEditor: View {
    @ObservedObject var model: AcronymsModel
    private let original: Acronym?
    @Environment(\.dismiss) private var dismiss
    @State private var acronym: String
    @State private var expansion: String
    @State private var description: String
    @State private var error: String?

    init(model: AcronymsModel, editing: AcronymsModel.Editing) {
        self.model = model
        if case .existing(let entry) = editing { original = entry } else { original = nil }
        _acronym = State(initialValue: original?.acronym ?? "")
        _expansion = State(initialValue: original?.expansion ?? "")
        _description = State(initialValue: original?.description ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(original == nil ? "Add Acronym" : "Edit Acronym").font(.headline)
            Form {
                TextField("Acronym:", text: $acronym)
                TextField("Full name:", text: $expansion)
                TextField("Description:", text: $description, prompt: Text("Optional"), axis: .vertical)
                    .lineLimit(4...8)
            }
            if let error {
                Text(error).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(original == nil ? "Add" : "Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(isBlank(acronym) || isBlank(expansion))
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func isBlank(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }

    private func save() {
        do {
            try model.save(
                Acronym(
                    acronym: acronym, expansion: expansion, description: description,
                    sources: original?.sources ?? []),
                replacing: original)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
