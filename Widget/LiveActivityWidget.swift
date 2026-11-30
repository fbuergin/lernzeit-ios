import WidgetKit
import SwiftUI
import ActivityKit
import AppIntents

/// Timer auf dem Sperrbildschirm und in der Dynamic Island.
struct LernzeitLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LernzeitActivityAttributes.self) { context in
            LockScreenActivityView(state: context.state)
                .padding(16)
                .activitySystemActionForegroundColor(Color(hex: context.state.colorHex))
                .widgetURL(URL(string: "lernzeit://today"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        Text(context.state.emoji).font(.title2)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(context.state.name).font(.headline).lineLimit(1)
                            Text(context.state.pausedAt == nil ? (context.state.subject ?? "läuft") : "pausiert")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    lzTimerText(start: context.state.effectiveStart, pausedAt: context.state.pausedAt)
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color(hex: context.state.colorHex))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 120, alignment: .trailing)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ActivityButtons(state: context.state).padding(.top, 6)
                }
            } compactLeading: {
                Text(context.state.emoji)
            } compactTrailing: {
                lzTimerText(start: context.state.effectiveStart, pausedAt: context.state.pausedAt)
                    .monospacedDigit()
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(hex: context.state.colorHex))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 56)
            } minimal: {
                Text(context.state.emoji)
            }
            .widgetURL(URL(string: "lernzeit://today"))
            .keylineTint(Color(hex: context.state.colorHex))
        }
    }
}

struct LockScreenActivityView: View {
    let state: LernzeitActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Text(state.emoji)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color(hex: state.colorHex).opacity(0.25)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.name).font(.headline).lineLimit(1)
                    Text(state.pausedAt == nil ? (state.subject ?? "Läuft") : "Pausiert")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                lzTimerText(start: state.effectiveStart, pausedAt: state.pausedAt)
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 140, alignment: .trailing)
            }
            ActivityButtons(state: state)
        }
    }
}

struct ActivityButtons: View {
    let state: LernzeitActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 10) {
            Button(intent: TogglePauseIntent()) {
                Label(state.pausedAt == nil ? "Pause" : "Weiter",
                      systemImage: state.pausedAt == nil ? "pause.fill" : "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .tint(Color(hex: state.colorHex))

            Link(destination: URL(string: "lernzeit://stop")!) {
                Label("Beenden", systemImage: "stop.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.red.opacity(0.85)))
            }
        }
    }
}
