import SwiftUI

/// Plain-text viewer + editor. Files larger than 2 MB open read-only to keep
/// memory predictable; smaller UTF-8/ASCII files can be saved in place.
struct TextViewerView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var loaded = false
    @State private var readOnly = false
    @State private var message: String?

    private let maxEditableBytes: Int64 = 2 * 1024 * 1024

    var body: some View {
        VStack(spacing: 0) {
            if loaded {
                if readOnly {
                    ScrollView {
                        Text(text).font(.system(.callout, design: .monospaced))
                            .textSelection(.enabled).padding()
                    }
                } else {
                    TextEditor(text: $text)
                        .font(.system(.callout, design: .monospaced))
                        .padding(8)
                }
            } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if !readOnly {
                    Button("Save") { save() }
                }
            }
        }
        .alert(item: Binding<AlertMessage?>(get: { message.map { AlertMessage(text: $0) } },
                                             set: { message = $0?.text })) { msg in
            Alert(title: Text("Text viewer"), message: Text(msg.text), dismissButton: .default(Text("OK")))
        }
        .onAppear(perform: load)
    }

    private func load() {
        HotdogAccessManager.shared.grantForMutation(url: url)
        do {
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
            readOnly = size > maxEditableBytes
            let handle = try FileHandle(forReadingFrom: url)
            let data = handle.readData(ofLength: Int(min(size, 4 * 1024 * 1024)))
            try? handle.close()
            text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) ?? "<binary data>"
            loaded = true
        } catch { message = error.localizedDescription }
    }

    private func save() {
        HotdogAccessManager.shared.grantForMutation(url: url)
        do {
            do { try Data(text.utf8).write(to: url, options: .atomic) }
            catch { try Data(text.utf8).write(to: url) } // other containers may refuse atomic temp files
            Haptics.success()
            message = "Saved."
        } catch { message = error.localizedDescription; Haptics.error() }
    }
}
