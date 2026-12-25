import SwiftUI
import CoreFoundation

/// Shared outline node for JSON and plist trees.
struct OutlineNode: Identifiable {
    let id = UUID()
    let key: String
    let valueSummary: String
    let children: [OutlineNode]?
    var isContainer: Bool { !(children ?? []).isEmpty }

    static func children(of object: Any?, depth: Int = 0) -> [OutlineNode] {
        guard let object, depth < 32 else { return [] }
        if let dict = object as? [String: Any] {
            return dict.map { OutlineNode(key: $0.key, valueSummary: summarize($0.value),
                                          children: children(of: $0.value, depth: depth + 1)) }
                .sorted { $0.key < $1.key }
        }
        if let array = object as? [Any] {
            return array.enumerated().map {
                OutlineNode(key: "[\($0.offset)]", valueSummary: summarize($0.element),
                            children: children(of: $0.element, depth: depth + 1))
            }
        }
        return []
    }

    static func summarize(_ value: Any?) -> String {
        guard let value else { return "null" }
        if value is [String: Any] { return "{…}" }
        if value is [Any] { return "[…]" }
        if let num = value as? NSNumber {
            return CFBooleanGetValue(num as CFBoolean) ? (num.boolValue ? "true" : "false")
                : String(describing: num)
        }
        if let date = value as? Date { return date.description }
        if let data = value as? Data { return "<data \(data.count) bytes>" }
        return String(describing: value)
    }
}

struct OutlineTreeView: View {
    let roots: [OutlineNode]
    var body: some View {
        List(roots) { node in
            OutlineGroup(node, children: \.children) { item in
                HStack {
                    Text(item.key).font(.system(.callout, design: .monospaced))
                    Spacer()
                    Text(item.valueSummary).font(.caption)
                        .foregroundStyle(AppTheme.secondaryText).lineLimit(1)
                }
            }
        }
    }
}

struct JSONTreeView: View {
    let url: URL
    @State private var roots: [OutlineNode] = []
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let errorMessage { Text(errorMessage).foregroundStyle(AppTheme.destructive).padding() }
            else if roots.isEmpty { ProgressView() }
            else { OutlineTreeView(roots: roots) }
        }
        .onAppear {
            HotdogAccessManager.shared.grantForMutation(url: url)
            do {
                let data = try Data(contentsOf: url)
                guard data.count <= 16 * 1024 * 1024 else { errorMessage = "File too large to outline."; return }
                let object = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
                roots = OutlineNode.children(of: object)
            } catch { errorMessage = "JSON: \(error.localizedDescription)" }
        }
    }
}

struct PlistTreeView: View {
    let url: URL
    @State private var roots: [OutlineNode] = []
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let errorMessage { Text(errorMessage).foregroundStyle(AppTheme.destructive).padding() }
            else if roots.isEmpty { ProgressView() }
            else { OutlineTreeView(roots: roots) }
        }
        .onAppear {
            HotdogAccessManager.shared.grantForMutation(url: url)
            do {
                let data = try Data(contentsOf: url)
                guard data.count <= 16 * 1024 * 1024 else { errorMessage = "File too large to outline."; return }
                let object = try PropertyListSerialization.propertyList(
                    from: data, options: [.mutableContainers], format: nil)
                roots = OutlineNode.children(of: object)
            } catch { errorMessage = "Plist (XML or binary): \(error.localizedDescription)" }
        }
    }
}
