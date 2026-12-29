import SwiftUI
import UIKit

let brandRed = Color(red: 0.84, green: 0.10, blue: 0.13)
let template = "-- New Roblox Lua script\n\n"
let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

@main
struct NexusXApp: App {
    var body: some Scene {
        WindowGroup { ScriptList().tint(brandRed) }
    }
}

struct ScriptList: View {
    @State private var names: [String] = []
    @State private var path: [String] = []
    @State private var newName = ""
    @State private var asking = false
    @State private var message = ""
    @State private var failed = false

    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(names, id: \.self) { name in
                    NavigationLink(name, value: name)
                }
                .onDelete(perform: delete)
            }
            .navigationTitle("NEXUS X")
            .navigationDestination(for: String.self) { Editor(name: $0) }
            .toolbar {
                Button("New") { newName = ""; asking = true }
            }
            .alert("New script", isPresented: $asking) {
                TextField("Name", text: $newName)
                Button("Create", action: create)
                Button("Cancel", role: .cancel) {}
            }
            .alert(message, isPresented: $failed) {
                Button("OK", role: .cancel) {}
            }
            .onAppear(perform: reload)
        }
    }

    func reload() {
        let all = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        names = all.filter { $0.hasSuffix(".lua") || $0.hasSuffix(".txt") }.sorted()
    }

    func fail(_ text: String) {
        message = text
        failed = true
    }

    func create() {
        var name = newName.trimmingCharacters(in: .whitespaces)
        if name.isEmpty || name.contains("/") || name.hasPrefix(".") {
            return fail("Enter a name without / or a leading dot")
        }
        if !name.hasSuffix(".lua") && !name.hasSuffix(".txt") { name += ".lua" }
        let url = folder.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) {
            return fail("That name already exists")
        }
        do {
            try template.write(to: url, atomically: true, encoding: .utf8)
            reload()
            path.append(name)
        } catch {
            fail(error.localizedDescription)
        }
    }

    func delete(_ offsets: IndexSet) {
        for i in offsets {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(names[i]))
        }
        reload()
    }
}

struct Editor: View {
    let name: String
    @Environment(\.scenePhase) private var phase
    @State private var text = ""
    @State private var loaded = false
    @State private var message = ""
    @State private var failed = false
    @State private var asking = false

    private var url: URL { folder.appendingPathComponent(name) }

    var body: some View {
        CodeView(text: $text)
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("AI") { asking = true }.disabled(!loaded)
                ShareLink(item: url)
                Button("Save", action: save)
            }
            .alert(message, isPresented: $failed) {
                Button("OK", role: .cancel) {}
            }
            .sheet(isPresented: $asking) { AssistantView(script: $text) }
            .onAppear(perform: load)
            .onDisappear(perform: save)
            .onChange(of: phase) { _, newPhase in
                if newPhase != .active { save() }
            }
    }

    // A file that failed to load is never saved over.
    func load() {
        do {
            text = try String(contentsOf: url, encoding: .utf8)
            loaded = true
        } catch {
            message = error.localizedDescription
            failed = true
        }
    }

    func save() {
        guard loaded else { return }
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            message = error.localizedDescription
            failed = true
        }
    }
}

// UITextView lets us turn off smart quotes, which would break Lua code.
struct CodeView: UIViewRepresentable {
    @Binding var text: String

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
        view.autocorrectionType = .no
        view.autocapitalizationType = .none
        view.spellCheckingType = .no
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.smartInsertDeleteType = .no
        view.keyboardDismissMode = .interactive
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        if view.text != text { view.text = text }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UITextViewDelegate {
        let parent: CodeView
        init(_ parent: CodeView) { self.parent = parent }
        func textViewDidChange(_ view: UITextView) { parent.text = view.text }
    }
}
