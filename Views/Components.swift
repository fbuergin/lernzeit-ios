import SwiftUI

// MARK: - Hintergrund mit weichen Farbflächen (damit das Glas etwas zum Brechen hat)

struct AppBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
            GeometryReader { geo in
                let w = geo.size.width
                ZStack {
                    Circle().fill(Theme.accent.opacity(scheme == .dark ? 0.55 : 0.35))
                        .frame(width: w * 0.9).offset(x: -w * 0.35, y: -geo.size.height * 0.32)
                    Circle().fill(Color(hex: "#F472B6").opacity(scheme == .dark ? 0.35 : 0.25))
                        .frame(width: w * 0.8).offset(x: w * 0.45, y: geo.size.height * 0.05)
                    Circle().fill(Color(hex: "#38BDF8").opacity(scheme == .dark ? 0.35 : 0.25))
                        .frame(width: w * 0.85).offset(x: -w * 0.2, y: geo.size.height * 0.42)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .blur(radius: 80)
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Liquid Glass (iOS 26) mit Material-Fallback für ältere Versionen

struct GlassCard: ViewModifier {
    var radius: CGFloat = 24
    var tint: Color? = nil

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(glass(), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            content
                .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.ultraThinMaterial))
                .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill((tint ?? .clear).opacity(0.12)))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6))
        }
    }

    @available(iOS 26.0, *)
    private func glass() -> Glass {
        if let tint { return Glass.regular.tint(tint.opacity(0.18)) }
        return Glass.regular
    }
}

struct LZButtonStyleMod: ViewModifier {
    var prominent: Bool
    var tint: Color

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                content.buttonStyle(.glassProminent).tint(tint)
            } else {
                content.buttonStyle(.glass).tint(tint)
            }
        } else {
            if prominent {
                content.buttonStyle(.borderedProminent).tint(tint)
            } else {
                content.buttonStyle(.bordered).tint(tint)
            }
        }
    }
}

extension View {
    func glassCard(radius: CGFloat = 24, tint: Color? = nil) -> some View {
        modifier(GlassCard(radius: radius, tint: tint))
    }

    func lzButton(prominent: Bool = false, tint: Color = Theme.accent) -> some View {
        modifier(LZButtonStyleMod(prominent: prominent, tint: tint))
            .controlSize(.large)
            .buttonBorderShape(.capsule)
    }

    func card(padding: CGFloat = 16, tint: Color? = nil) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(tint: tint)
    }
}

// MARK: - Kleine Bausteine

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(title.uppercased())
            Spacer()
            if let trailing { Text(trailing) }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 6)
        .padding(.top, 10)
    }
}

struct KPITile: View {
    let title: String
    let value: String
    var detail: String? = nil
    var detailColor: Color = .secondary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote.weight(.medium)).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            if let detail {
                Text(detail).font(.caption.weight(.semibold)).foregroundStyle(detailColor).lineLimit(1)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 22)
    }
}

struct Chip: View {
    let title: String
    let selected: Bool
    var color: Color = Theme.accent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(selected ? color : Color.secondary.opacity(0.15)))
                .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

struct SubjectTag: View {
    let name: String
    let colorHex: String

    var body: some View {
        Text(name)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(Color(hex: colorHex).opacity(0.25)))
    }
}

/// Abschnitte eines Blocks, z. B. „● Analysis 0:45h  ● Chemie 0:20h“.
struct PartsLine: View {
    let spans: [PartSpan]
    let data: AppData
    var showTimes = false

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach(Array(spans.enumerated()), id: \.offset) { _, p in
                HStack(spacing: 5) {
                    Circle().fill(Color(hex: data.subjectColor(p.subject))).frame(width: 8, height: 8)
                    Text(AppData.subjectName(p.subject)
                         + (showTimes ? " · \(Fmt.clock(Date(ms: p.start)))–\(Fmt.clock(Date(ms: p.end)))" : "")
                         + " · \(Fmt.short(p.netMin))")
                        .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                }
            }
        }
    }
}

struct GoalRing: View {
    let progress: Double
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(AngularGradient(colors: [Theme.accent, Theme.accent2, Theme.accent], center: .center),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6), value: progress)
        }
    }
}

struct SessionRow: View {
    let session: Session
    let act: Act

    var body: some View {
        HStack(spacing: 12) {
            Text(act.emoji)
                .font(.title3)
                .frame(width: 38, height: 38)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color(hex: act.color).opacity(0.22)))
            VStack(alignment: .leading, spacing: 2) {
                Text(act.name).font(.body.weight(.medium)).lineLimit(1)
                Text(subtitle).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(Fmt.short(session.netMin)).font(.body.weight(.semibold)).monospacedDigit()
        }
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        var parts: [String] = []
        if let s = session.subject, !s.isEmpty { parts.append(s) }
        parts.append("\(Fmt.clock(session.startDate))–\(session.isLive ? "jetzt" : Fmt.clock(session.endDate))")
        if session.pauseMin >= 1 { parts.append("\(Int(session.pauseMin.rounded())) min Pause") }
        if !session.note.isEmpty { parts.append(session.note) }
        return parts.joined(separator: " · ")
    }
}

/// Zeitstrahl eines Tages mit farbigen Blöcken.
struct DayTimeline: View {
    let data: AppData
    let day: Date
    let now: Date
    @State private var selectedId: String?

    var body: some View {
        let d0 = Cal.sod(day), d1 = Cal.addDays(d0, 1)
        let sessions = data.allSessions(now: now)
            .filter { $0.end > d0.ms && $0.start < d1.ms }
            .sorted { $0.start < $1.start }
        let range = hourRange(sessions, d0: d0, d1: d1)
        let a = d0.addingTimeInterval(Double(range.lowerBound) * 3600)
        let span = Double(range.upperBound - range.lowerBound) * 3600
        let withSubject = sessions.filter { ($0.subject ?? "").isEmpty == false }

        VStack(alignment: .leading, spacing: 6) {
            lane(sessions, d0: d0, d1: d1, a: a, span: span, height: 38) { data.act(of: $0).color }

            if !withSubject.isEmpty {
                Text("FÄCHER").font(.caption2.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 2)
                lane(withSubject, d0: d0, d1: d1, a: a, span: span, height: 16) { data.subjectColor($0.subject) }
            }

            GeometryReader { geo in
                let step = range.count > 12 ? 3 : 2
                ForEach(Array(stride(from: range.lowerBound, through: range.upperBound, by: step)), id: \.self) { h in
                    Text("\(h)")
                        .font(.caption2).foregroundStyle(.secondary)
                        .position(x: Double(h - range.lowerBound) / Double(range.upperBound - range.lowerBound) * geo.size.width, y: 6)
                }
            }
            .frame(height: 14)

            if sessions.isEmpty {
                Text("Noch nichts erfasst.").font(.footnote).foregroundStyle(.secondary)
            } else {
                let acts = uniqueActs(sessions)
                FlowRow(items: acts) { act in
                    HStack(spacing: 5) {
                        Circle().fill(Color(hex: act.color)).frame(width: 8, height: 8)
                        Text(act.name).font(.caption).foregroundStyle(.secondary)
                    }
                }

                // Details zum angetippten Block
                Group {
                    if let id = selectedId, let s = sessions.first(where: { $0.id == id }) {
                        detail(s)
                    } else {
                        Text("Tippe auf einen Block, um Zeiten & Fach zu sehen.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.secondary.opacity(0.12)))
                .padding(.top, 4)
            }
        }
        .sensoryFeedback(.selection, trigger: selectedId)
    }

    private func lane(_ items: [Session], d0: Date, d1: Date, a: Date, span: Double, height: CGFloat,
                      color: @escaping (Session) -> String) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height > 20 ? 10 : 6, style: .continuous).fill(Color.secondary.opacity(0.13))
                ForEach(items) { s in
                    let l = frac(max(s.startDate, d0), a, span)
                    let r = frac(min(s.endDate, d1), a, span)
                    let selected = selectedId == s.id
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(hex: color(s)))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary, lineWidth: selected ? 2 : 0))
                        .frame(width: max((r - l) * geo.size.width, 4))
                        .offset(x: l * geo.size.width)
                        .onTapGesture {
                            withAnimation(.snappy) { selectedId = selected ? nil : s.id }
                        }
                }
                if now >= a && now < a.addingTimeInterval(span) {
                    Rectangle().fill(Color.red).frame(width: 2)
                        .offset(x: frac(now, a, span) * geo.size.width)
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: height > 20 ? 10 : 6, style: .continuous))
    }

    private func detail(_ s: Session) -> some View {
        let act = data.act(of: s)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(Color(hex: act.color)).frame(width: 9, height: 9)
                Text("\(act.emoji) \(act.name)").font(.subheadline.weight(.semibold))
                if let subj = s.subject, !subj.isEmpty {
                    SubjectTag(name: subj, colorHex: data.subjectColor(subj))
                }
            }
            let line = "\(Fmt.clock(s.startDate)) – \(s.isLive ? "jetzt" : Fmt.clock(s.endDate)) · **\(Fmt.dur(s.netMin))** netto"
                + (s.pauseMin >= 1 ? " · \(Int(s.pauseMin.rounded())) min Pause" : "")
            Text(LocalizedStringKey(line))
                .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
            if !s.note.isEmpty {
                Text("📝 \(s.note)").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func frac(_ t: Date, _ a: Date, _ span: Double) -> Double {
        min(max(t.timeIntervalSince(a) / span, 0), 1)
    }

    private func hourRange(_ sessions: [Session], d0: Date, d1: Date) -> ClosedRange<Int> {
        var sh = 7, eh = 22
        for s in sessions {
            sh = min(sh, Int(floor(max(s.startDate, d0).timeIntervalSince(d0) / 3600)))
            eh = max(eh, Int(ceil(min(s.endDate, d1).timeIntervalSince(d0) / 3600)))
        }
        sh = min(max(sh, 0), 23)
        eh = min(max(eh, sh + 1), 24)
        return sh...eh
    }

    private func uniqueActs(_ sessions: [Session]) -> [Act] {
        var seen = Set<String>()
        var out: [Act] = []
        for s in sessions {
            let a = data.act(of: s)
            if seen.insert(a.key).inserted { out.append(a) }
        }
        return out
    }
}

/// Einfache umbrechende Zeile (für Legenden / Chips).
struct FlowRow<Item: Identifiable, Content: View>: View {
    let items: [Item]
    @ViewBuilder let content: (Item) -> Content

    var body: some View {
        FlowLayout(spacing: 10) {
            ForEach(items) { content($0) }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > maxW { x = 0; y += rowH + spacing; rowH = 0 }
            x += s.width + spacing
            rowH = max(rowH, s.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}

enum EditTarget: Identifiable {
    case new
    case session(Session)

    var id: String {
        switch self {
        case .new: return "new"
        case .session(let s): return s.id
        }
    }
}
