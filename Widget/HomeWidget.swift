import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Daten

struct LZEntry: TimelineEntry {
    let date: Date
    let data: AppData
}

struct LZProvider: TimelineProvider {
    func placeholder(in context: Context) -> LZEntry {
        LZEntry(date: Date(), data: .defaults)
    }

    func getSnapshot(in context: Context, completion: @escaping (LZEntry) -> Void) {
        completion(LZEntry(date: Date(), data: AppData.load() ?? .defaults))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LZEntry>) -> Void) {
        let data = AppData.load() ?? .defaults
        let now = Date()
        // Alle 15 Minuten neu berechnen, damit die Tagessumme aktuell bleibt.
        let entries = (0..<8).map { LZEntry(date: now.addingTimeInterval(Double($0) * 900), data: data) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct LernzeitHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LernzeitHome", provider: LZProvider()) { entry in
            HomeWidgetView(entry: entry)
        }
        .configurationDisplayName("Lernzeit")
        .description("Laufender Timer, Tagesziel und Schnellstart.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

// MARK: - Ansichten

private extension LZEntry {
    var today: Aggregate {
        let d0 = Cal.sod(date)
        return data.aggregate(from: d0, to: Cal.addDays(d0, 1), now: date)
    }
    var goal: Double { Double(max(data.settings.goalMin, 1)) }
}

struct HomeWidgetView: View {
    let entry: LZEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            CircularWidget(entry: entry).containerBackground(for: .widget) { Color.clear }
        case .accessoryRectangular:
            RectWidget(entry: entry).containerBackground(for: .widget) { Color.clear }
        case .systemMedium:
            MediumWidget(entry: entry).containerBackground(for: .widget) { WidgetBackground() }
        default:
            SmallWidget(entry: entry).containerBackground(for: .widget) { WidgetBackground() }
        }
    }
}

struct WidgetBackground: View {
    var body: some View {
        ZStack {
            Color(uiColor: .systemBackground)
            LinearGradient(colors: [Theme.accent.opacity(0.28), Theme.accent2.opacity(0.12), .clear],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct WidgetRing: View {
    let progress: Double
    var body: some View {
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 7)
            Circle().trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

/// Anzeige einer laufenden Session (Timer + Pause/Beenden).
struct ActiveWidgetBlock: View {
    let active: ActiveSession
    let act: Act
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(act.emoji).font(.title3)
                Spacer()
                Text(active.isPaused ? "Pausiert" : "Läuft")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(active.isPaused ? Color.orange : Color(hex: act.color))
            }
            Text(act.name).font(.subheadline.weight(.semibold)).lineLimit(1)
            lzTimerText(start: active.effectiveStart, pausedAt: active.pausedDate)
                .font(.system(size: compact ? 26 : 30, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                if !act.idle {
                    Button(intent: TogglePauseIntent()) {
                        Image(systemName: active.isPaused ? "play.fill" : "pause.fill")
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .tint(Color(hex: act.color))
                }
                if compact {
                    // Kleine Widgets erlauben keine Links → Tippen aufs Widget öffnet den Beenden-Dialog
                    Image(systemName: "stop.fill")
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(Capsule().fill(Color.red))
                } else {
                    Link(destination: URL(string: "lernzeit://stop")!) {
                        Image(systemName: "stop.fill")
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .background(Capsule().fill(Color.red))
                    }
                }
            }
            .font(.footnote.weight(.bold))
        }
    }
}

struct SmallWidget: View {
    let entry: LZEntry

    var body: some View {
        if let a = entry.data.active {
            ActiveWidgetBlock(active: a, act: entry.data.act(a.cat, a.sub), compact: true)
                .widgetURL(URL(string: "lernzeit://stop"))
        } else {
            let ag = entry.today
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    WidgetRing(progress: ag.study / entry.goal)
                    Text("\(Int(ag.study / entry.goal * 100))%").font(.caption.weight(.bold))
                }
                .frame(width: 56, height: 56)
                Spacer(minLength: 0)
                Text("Lernzeit heute").font(.caption).foregroundStyle(.secondary)
                Text(Fmt.short(ag.study)).font(.title2.weight(.bold)).monospacedDigit()
                Text("Ziel \(Fmt.short(entry.goal))").font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(URL(string: "lernzeit://today"))
        }
    }
}

struct MediumWidget: View {
    let entry: LZEntry

    var body: some View {
        let ag = entry.today
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                ZStack {
                    WidgetRing(progress: ag.study / entry.goal)
                    Text("\(Int(ag.study / entry.goal * 100))%").font(.caption.weight(.bold))
                }
                .frame(width: 54, height: 54)
                Spacer(minLength: 0)
                Text("Lernzeit heute").font(.caption).foregroundStyle(.secondary)
                Text(Fmt.short(ag.study)).font(.title3.weight(.bold)).monospacedDigit()
                Text("Gesamt \(Fmt.short(ag.total))").font(.caption2).foregroundStyle(.secondary)
            }
            .frame(width: 100, alignment: .leading)

            if let a = entry.data.active {
                ActiveWidgetBlock(active: a, act: entry.data.act(a.cat, a.sub))
            } else {
                let acts = Array(entry.data.selectableActs.prefix(4))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(acts) { act in
                        Button(intent: StartBlockIntent(key: act.key)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(act.emoji).font(.body)
                                Text(act.name).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                            .padding(.horizontal, 8)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(hex: act.color).opacity(0.2)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct RectWidget: View {
    let entry: LZEntry

    var body: some View {
        if let a = entry.data.active {
            let act = entry.data.act(a.cat, a.sub)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(act.emoji) \(act.name)").font(.headline).lineLimit(1)
                lzTimerText(start: a.effectiveStart, pausedAt: a.pausedDate)
                    .font(.title2.weight(.semibold)).monospacedDigit()
                Text(a.isPaused ? "pausiert" : "läuft").font(.caption2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            let ag = entry.today
            VStack(alignment: .leading, spacing: 2) {
                Text("📚 Lernzeit heute").font(.headline)
                Text(Fmt.short(ag.study)).font(.title2.weight(.semibold)).monospacedDigit()
                ProgressView(value: min(ag.study / entry.goal, 1))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct CircularWidget: View {
    let entry: LZEntry

    var body: some View {
        let ag = entry.today
        Gauge(value: min(ag.study / entry.goal, 1)) {
            Text("📚")
        } currentValueLabel: {
            Text(Fmt.short(ag.study)).minimumScaleFactor(0.5)
        }
        .gaugeStyle(.accessoryCircular)
    }
}
