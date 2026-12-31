import AppIntents
import Foundation

struct CaptureThoughtIntent: AppIntent {
    static var title: LocalizedStringResource = "Capture a Thought"
    static var description = IntentDescription("Add text to an existing list. Say: Add a neighborhood tool library to my list Business Ideas.")
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Capture command", requestValueDialog: "What would you like to capture? Say the thought, followed by ‘to my list’ and the list name.")
    var command: String

    static var parameterSummary: some ParameterSummary { Summary("Capture \(\.$command)") }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let confirmation: String
        do {
            #if os(watchOS)
            confirmation = try await WatchBridge.shared.capture(command: command, requestID: UUID())
            #else
            confirmation = try GatherStore.shared.capture(command: command, requestID: UUID()).confirmation
            #endif
        } catch {
            // Never manufacture a success response. A transport failure can mean the
            // iPhone saved but its reply was lost; the bridge explicitly says so.
            throw error
        }
        return .result(value: confirmation, dialog: IntentDialog(stringLiteral: confirmation))
    }
}

struct GatherShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CaptureThoughtIntent(), phrases: [
            "Capture with \(.applicationName)",
            "Add a thought with \(.applicationName)"
        ], shortTitle: "Capture a Thought", systemImageName: "text.badge.plus")
    }
}
