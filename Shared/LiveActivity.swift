import ActivityKit
import Foundation

struct LernzeitActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var name: String
        var emoji: String
        var colorHex: String
        var subject: String?
        /// Start minus abgeschlossene Pausen → Timer zeigt Netto-Zeit.
        var effectiveStart: Date
        var pausedAt: Date?
    }

    var sessionId: String
}

#if !WIDGET_EXTENSION
/// Hält die Live Activity (Sperrbildschirm + Dynamic Island) mit der laufenden Session synchron.
enum LiveActivityManager {
    @MainActor
    static func sync(with data: AppData) {
        let running = Activity<LernzeitActivityAttributes>.activities

        guard let a = data.active else {
            Task {
                for activity in running { await activity.end(nil, dismissalPolicy: .immediate) }
            }
            return
        }

        let act = data.act(a.cat, a.sub)
        let state = LernzeitActivityAttributes.ContentState(
            name: act.name, emoji: act.emoji, colorHex: act.color, subject: a.subject,
            effectiveStart: a.effectiveStart, pausedAt: a.pausedDate)
        let content = ActivityContent(state: state, staleDate: nil)
        let sessionId = a.id

        Task {
            var found = false
            for activity in running {
                if activity.attributes.sessionId == sessionId {
                    found = true
                    await activity.update(content)
                } else {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
            if !found && ActivityAuthorizationInfo().areActivitiesEnabled {
                _ = try? Activity.request(attributes: LernzeitActivityAttributes(sessionId: sessionId),
                                          content: content, pushType: nil)
            }
        }
    }
}
#endif
