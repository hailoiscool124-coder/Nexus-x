import AIKit
import OpenUI
import SwiftUI

@MainActor @Observable final class ChatMessage: Identifiable {
    let id = UUID()
    let isUser: Bool
    var text: String
    var isStreaming: Bool
    var state = OpenUIState([:])

    init(isUser: Bool, text: String, isStreaming: Bool = false) {
        self.isUser = isUser
        self.text = text
        self.isStreaming = isStreaming
    }
}

private struct Frame: Decodable {
    let delta: String?
    let error: String?
    let done: Bool?
}

private struct Turn: Encodable {
    let role: String
    let content: String
}

private struct Payload: Encodable {
    let messages: [Turn]
    let script: String
}

struct AssistantView: View {
    @Binding var script: String
    @Environment(\.dismiss) private var dismiss
    @AppStorage("serverURL") private var serverURL = ""
    @AppStorage("appPassword") private var password = ""
    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var busy = false
    @State private var error = ""
    @State private var settings = false
    @State private var added = false

    var body: some View {
        NavigationStack {
            VStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if messages.isEmpty {
                            Text("Ask about your Lua script.").foregroundStyle(.secondary)
                        }
                        ForEach(messages) { MessageRow(message: $0, send: send) }
                        if !error.isEmpty { Text(error).foregroundStyle(.red) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                }
                .defaultScrollAnchor(.bottom)
                HStack {
                    TextField("Message", text: $input, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                    Button("Send") { send(input); input = "" }
                        .disabled(busy || input.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding()
            }
            .navigationTitle("Assistant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("Setup") { settings = true } }
            }
            .alert("Server setup", isPresented: $settings) {
                TextField("https://your-app.vercel.app", text: $serverURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("App password", text: $password)
                Button("Done", role: .cancel) {}
            }
            .alert("Added to the end of your script", isPresented: $added) {
                Button("OK", role: .cancel) {}
            }
            .environment(\.insertCode) { code in
                script += (script.hasSuffix("\n") ? "" : "\n") + code + "\n"
                added = true
            }
        }
    }

    func send(_ text: String) {
        guard !busy else { return }
        let base = serverURL.trimmingCharacters(in: .whitespaces)
        guard base.hasPrefix("https://"), let url = URL(string: base)?.appendingPathComponent("api/chat") else {
            error = "Tap Setup and enter your server's https address."
            return
        }
        error = ""
        busy = true
        messages.append(ChatMessage(isUser: true, text: text))
        let history = messages.suffix(11).map { Turn(role: $0.isUser ? "user" : "assistant", content: $0.text) }
        let reply = ChatMessage(isUser: false, text: "", isStreaming: true)
        messages.append(reply)

        Task {
            defer {
                reply.isStreaming = false
                busy = false
                if reply.text.isEmpty { messages.removeAll { $0.id == reply.id } }
            }
            do {
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue(password, forHTTPHeaderField: "X-App-Password")
                request.httpBody = try JSONEncoder().encode(Payload(messages: history, script: script))
                let (bytes, response) = try await URLSession.shared.bytes(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard status == 200 else {
                    error = status == 401 ? "Wrong app password." : "Server error \(status)."
                    return
                }
                var finished = false
                for try await line in bytes.lines where line.hasPrefix("data: ") {
                    guard let frame = try? JSONDecoder().decode(Frame.self, from: Data(line.dropFirst(6).utf8)) else { continue }
                    if let delta = frame.delta { reply.text += delta }
                    if let message = frame.error { error = message; finished = true }
                    if frame.done == true { finished = true }
                }
                if !finished { error = "The reply was cut off." }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct MessageRow: View {
    @Bindable var message: ChatMessage
    let send: (String) -> Void

    var body: some View {
        if message.isUser {
            Text(message.text)
                .padding(10)
                .background(brandRed.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        } else if message.text.isEmpty {
            ProgressView()
        } else {
            OpenUIView(message.text, isStreaming: message.isStreaming, state: $message.state)
                .openUILibrary(AILibrary.library)
                .onOpenUIAction { (event: OpenUIActionEvent) in
                    if case .continueConversation(let text, _, _) = event { send(text) }
                }
        }
    }
}
