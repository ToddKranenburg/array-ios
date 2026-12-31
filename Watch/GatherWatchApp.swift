import SwiftUI
import AVFoundation

@main
struct GatherWatchApp: App {
    init() { WatchBridge.shared.start() }
    var body: some Scene { WindowGroup { WatchCaptureView() } }
}

@MainActor
final class WatchSpeaker: ObservableObject {
    private let synthesizer = AVSpeechSynthesizer()
    func speak(_ text: String) {
        synthesizer.stopSpeaking(at: .immediate)
        synthesizer.speak(AVSpeechUtterance(string: text))
    }
}

struct WatchCaptureView: View {
    @StateObject private var speaker = WatchSpeaker()
    @State private var command = ""
    @State private var busy = false
    @State private var message = ""
    @State private var failed = false
    @State private var saved = false
    @State private var requestID = UUID()
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Keep a thought.").font(.headline)
                    Text("Dictate: ‘Add a tool library to my list Business Ideas.’").font(.caption).foregroundStyle(.secondary)
                    TextField("Capture command", text: $command)
                        .disabled(busy)
                        .onChange(of: command) { _, _ in requestID = UUID(); failed = false; saved = false; message = "" }
                    Button {
                        busy = true
                        let submittedCommand = command
                        let submittedID = requestID
                        Task { @MainActor in
                            do {
                                let result = try await WatchBridge.shared.capture(command: submittedCommand, requestID: submittedID)
                                saved = true
                                failed = false
                                message = result
                                speaker.speak(result)
                            } catch {
                                failed = true
                                message = error.localizedDescription
                                speaker.speak(message)
                            }
                            busy = false
                        }
                    } label: {
                        if busy { ProgressView() } else { Label(saved ? "Saved" : (failed ? "Retry" : "Save thought"), systemImage: "plus") }
                    }.buttonStyle(.borderedProminent)
                        .disabled(busy || saved || command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if !message.isEmpty { Text(message).font(.caption).accessibilityLabel(message) }
                }.padding(.horizontal, 4)
            }.navigationTitle("array")
        }
    }
}
