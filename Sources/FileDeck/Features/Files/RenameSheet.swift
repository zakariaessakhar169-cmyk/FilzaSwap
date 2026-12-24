import SwiftUI

struct RenameSheet: View {
    let item: FileItem
    @ObservedObject var model: FilesModel
    @Environment(\.dismiss) private var dismiss
    @State private var text: String

    init(item: FileItem, model: FilesModel) {
        self.item = item
        self.model = model
        _text = State(initialValue: item.name)
    }

    var body: some View {
        NavigationView {
            Form {
                TextField("File name", text: $text)
                    .font(.system(.body, design: .monospaced))
            }
            .navigationTitle("Rename")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = text.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty, trimmed != item.name else { dismiss(); return }
                        model.rename(item, newName: trimmed)
                        dismiss()
                    }
                }
            }
        }
    }
}
