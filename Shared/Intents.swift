import AppIntents
import Foundation

// Diese Intents laufen bei Knopfdruck im Widget oder in der Dynamic Island,
// ohne dass die App geöffnet wird.

struct StartBlockIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Block starten"

    @Parameter(title: "Aktivität")
    var key: String

    init() {}
    init(key: String) { self.key = key }

    @MainActor
    func perform() async throws -> some IntentResult {
        Store.shared.reload()
        Store.shared.start(key: key)
        return .result()
    }
}

struct TogglePauseIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause / Weiter"

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        Store.shared.reload()
        Store.shared.togglePause()
        return .result()
    }
}
