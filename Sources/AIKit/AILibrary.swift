import OpenUI
import SwiftUI
#if os(iOS)
import UIKit
#endif

private struct InsertCodeKey: EnvironmentKey {
    static let defaultValue: ((String) -> Void)? = nil
}

public extension EnvironmentValues {
    /// Set by the app: adds code to the open script.
    var insertCode: ((String) -> Void)? {
        get { self[InsertCodeKey.self] }
        set { self[InsertCodeKey.self] = newValue }
    }
}

/// The whole reply. children are shown top to bottom.
@OpenUIComponent
struct Answer: View {
    var children: OpenUIChildren
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { children }
    }
}

/// A paragraph of plain explanation.
@OpenUIComponent
struct TextBlock: View {
    var text: String
    var body: some View {
        Text(text).textSelection(.enabled)
    }
}

/// Numbered steps.
@OpenUIComponent
struct Steps: View {
    var items: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(items.indices, id: \.self) { i in
                Text("\(i + 1). \(items[i])")
            }
        }
    }
}

/// Lua code the user can copy or insert into their script. title says what it does.
@OpenUIComponent
struct CodeBlock: View {
    var code: String
    var title: String?
    @Environment(\.insertCode) private var insertCode
    @Environment(\.openUIIsStreaming) private var isStreaming
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).font(.headline) }
            ScrollView(.horizontal) {
                Text(code).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
            }
            HStack {
                Button("Copy") {
                    #if os(iOS)
                    UIPasteboard.general.string = code
                    #endif
                }
                Button("Add to script") { insertCode?(code) }
            }
            .buttonStyle(.bordered)
            .disabled(isStreaming)
        }
        .padding(10)
        .background(Color.gray.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

/// A follow-up button. Pressing it sends its label as the next message.
@OpenUIName("Button")
@OpenUIComponent
struct FollowUp: View {
    var label: String
    var action: OpenUIActionPlan?
    @Environment(\.openUITrigger) private var trigger
    @Environment(\.openUIIsStreaming) private var isStreaming
    var body: some View {
        Button(label) { trigger(label, action, validateForm: false) }
            .buttonStyle(.borderedProminent)
            .disabled(isStreaming)
    }
}

public enum AILibrary {
    public static let library = OpenUILibrary(
        root: Answer.self,
        components: [Answer.self, TextBlock.self, Steps.self, CodeBlock.self, FollowUp.self])
}
