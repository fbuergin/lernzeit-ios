import SwiftUI
import Charts

enum StatsMode: String, CaseIterable, Identifiable {
    case day = "Tag", week = "Woche", month = "Monat"
    var id: String { rawValue }
}

struct ActMinutes: Identifiable {
    let act: Act
    let min: Double
    var id: String { act.key }
}

struct BarPoint: Identifiable {
    let id = UUID()
    let label: String
    let color: String
    let hours: Double
}

struct StatsView: View {
    @EnvironmentObject var store: Store
    @State private var mode: StatsMode = .week
    @State private var anchor = Date()
    @State private var studyOnly = false
    @State private var bySubject = false

    var body: some View {
        NavigationStack {
            ScrollView {
                content(now: Date())
                    .padding(.horizontal, 16)
                    .padding(.bottom, 30)
            }
            .background(AppBackground())
            .navigationTitle("Statistik")
        }
    }

    // MARK: Zeitraum

    private func range(_ t: Date) -> (Date, Date) {
        switch mode {
        case .day: let a = Cal.sod(t); return (a, Cal.addDays(a, 1))
        case .week: let a = Cal.sow(t); return (a, Cal.addDays(a, 7))
        case .month: let a = Cal.som(t); return (a, Cal.addMonths(a, 1))
        }
    }

    private func shift(_ n: Int) {
        switch mode {
        case .day: anchor = Cal.addDays(anchor, n)
        case .week: anchor = Cal.addDays(anchor, 7 * n)
        case .month: anchor = Cal.addMonths(anchor, n)
        }
    }

    private func label(_ a: Date, _ b: Date, now: Date) -> String {
        switch mode {
        case .day: return Fmt.dayLabel(a, now: now)
        case .week:
            if a == Cal.sow(now) { return "Diese Woche" }
            return "\(Fmt.date(a, "dMMM")) – \(Fmt.date(Cal.addDays(b, -1), "dMMM"))"
        case .month: return Fmt.date(a, "MMMMyyyy")
        }
    }

    private func items(_ ag: Aggregate) -> [ActMinutes] {
        if bySubject {
            let data = store.data
            return ag.subjAct
                .map { s, acts in
                    ActMinutes(act: Act(key: "s:" + s, cat: "", sub: nil, name: AppData.subjectName(s), emoji: "📘",
                                        color: data.subjectColor(s), study: true, catName: "", archived: false),
                               min: acts.values.reduce(0, +))
                }
                .filter { $0.min > 0.5 }
                .sorted { $0.min > $1.min }
        }
        let m = store.data.acts
        return ag.byAct
            .compactMap { key, v -> ActMinutes? in
                let act = m[key] ?? .unknown
                guard v > 0.5, !studyOnly || act.study else { return nil }
                return ActMinutes(act: act, min: v)
            }
            .sorted { $0.min > $1.min }
    }

    private func value(_ ag: Aggregate) -> Double { items(ag).reduce(0) { $0 + $1.min } }
    private var centerLabel: String { bySubject ? "nach Fach" : (studyOnly ? "Lernen" : "gesamt") }

    // MARK: Inhalt

    @ViewBuilder
    private func content(now: Date) -> some View {
        let data = store.data
        let cur = range(anchor)
        let a = cur.0, b = cur.1
        let prev = range(mode == .month ? Cal.addMonths(a, -1) : Cal.addDays(a, mode == .day ? -1 : -7))
        let ag = data.aggregate(from: a, to: b, now: now)
        let pg = data.aggregate(from: prev.0, to: prev.1, now: now)
        let its = items(ag)
        let byDay = data.studyByDay(now: now)
        let goal = Double(data.settings.goalMin)
        let lastDay = min(b, Cal.addDays(Cal.sod(now), 1))
        let elapsedDays = max(1, Int(ceil(lastDay.timeIntervalSince(a) / 86400)))
        let goalDays = (0..<elapsedDays).filter { (byDay[Cal.addDays(a, $0)] ?? 0) >= goal }.count

        VStack(alignment: .leading, spacing: 14) {
            Picker("Zeitraum", selection: $mode) {
                ForEach(StatsMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            HStack {
                Button { withAnimation { shift(-1) } } label: { Image(systemName: "chevron.left").frame(width: 40, height: 40) }
                    .buttonStyle(.plain).glassCard(radius: 20)
                Spacer()
                Text(label(a, b, now: now)).font(.headline)
                Spacer()
                Button { withAnimation { shift(1) } } label: { Image(systemName: "chevron.right").frame(width: 40, height: 40) }
                    .buttonStyle(.plain).glassCard(radius: 20)
                    .disabled(b > now)
                    .opacity(b > now ? 0.35 : 1)
            }
            .foregroundStyle(Theme.accent)

            HStack(spacing: 8) {
                Picker("Gruppierung", selection: $bySubject.animation()) {
                    Text("Aktivitäten").tag(false)
                    Text("Fächer").tag(true)
                }
                .pickerStyle(.segmented)
                if !bySubject {
                    Picker("Filter", selection: $studyOnly) {
                        Text("Alles").tag(false)
                        Text("Nur Lernen").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
            }

            // Kennzahlen
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                let d = delta(ag.study, pg.study)
                KPITile(title: "Lernzeit", value: Fmt.short(ag.study), detail: d?.0, detailColor: d?.1 ?? .secondary)
                if mode == .day {
                    let dt = delta(ag.total, pg.total)
                    KPITile(title: "Gesamt erfasst", value: Fmt.short(ag.total), detail: dt?.0, detailColor: dt?.1 ?? .secondary)
                    KPITile(title: "Sessions", value: "\(ag.count)", detail: ag.count > 0 ? "Ø \(Fmt.dur(ag.total / Double(ag.count)))" : nil)
                    KPITile(title: "Pausen", value: Fmt.dur(ag.pause),
                            detail: ag.total > 0 ? "\(Int((ag.pause / (ag.total + ag.pause) * 100).rounded()))% der Zeit" : nil)
                } else {
                    KPITile(title: "Ø Lernzeit / Tag", value: Fmt.short(ag.study / Double(elapsedDays)), detail: "über \(elapsedDays) Tage")
                    KPITile(title: "Ziel erreicht", value: "\(goalDays)/\(elapsedDays)", detail: "Tage")
                    KPITile(title: "Sessions", value: "\(ag.count)", detail: ag.longest > 0 ? "längste \(Fmt.short(ag.longest))" : nil)
                }
            }

            switch mode {
            case .day:
                VStack(alignment: .leading, spacing: 12) {
                    Text("Zeitstrahl").font(.headline)
                    DayTimeline(data: data, day: a, now: now)
                }.card()
                donutCard(its, total: value(ag))
            case .week:
                let buckets = (0..<7).map { i -> (String, Date, Date) in
                    let d = Cal.addDays(a, i); return (Cal.weekdays[i], d, Cal.addDays(d, 1))
                }
                barCard(title: "Wochenverlauf", buckets: buckets, now: now, showGoal: studyOnly || bySubject)
                donutCard(its, total: value(ag))
            case .month:
                calendarCard(from: a, to: b, byDay: byDay, now: now)
                let weeks = stride(from: 0, to: 6, by: 1).compactMap { i -> (String, Date, Date)? in
                    let w = Cal.addDays(Cal.sow(a), i * 7)
                    guard w < b else { return nil }
                    return ("KW\(Cal.weekOfYear(w))", max(w, a), min(Cal.addDays(w, 7), b))
                }
                barCard(title: "Pro Woche", buckets: weeks, now: now, showGoal: false)
                donutCard(its, total: value(ag))
            }

            subjectAnalysisCard(ag)

            if !bySubject {
                breakdownCard(title: "Aufschlüsselung", items: its)
            }

            if mode == .day {
                let blocks = data.allSessions(now: now)
                    .filter { $0.end > a.ms && $0.start < b.ms }
                    .sorted { $0.start < $1.start }
                if !blocks.isEmpty {
                    SectionHeader(title: "Alle Blöcke")
                    VStack(spacing: 0) {
                        ForEach(Array(blocks.enumerated()), id: \.element.id) { i, s in
                            if i > 0 { Divider().padding(.leading, 66) }
                            SessionRow(session: s, act: data.act(of: s))
                                .padding(.horizontal, 16).padding(.vertical, 11)
                        }
                    }
                    .glassCard()
                }
            }

            insights(now: now)
        }
    }

    private func delta(_ cur: Double, _ prev: Double) -> (String, Color)? {
        if prev < 1 && cur < 1 { return nil }
        if prev < 1 { return ("neu ↑", .green) }
        let p = Int(((cur - prev) / prev * 100).rounded())
        return ("\(p >= 0 ? "↑" : "↓") \(abs(p))% vs. vorher", p >= 0 ? .green : .red)
    }

    // MARK: Karten

    private func donutCard(_ its: [ActMinutes], total: Double) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Verteilung").font(.headline)
            if its.isEmpty {
                Text("Keine Daten in diesem Zeitraum").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 20)
            } else {
                HStack(spacing: 18) {
                    Chart(its) { it in
                        SectorMark(angle: .value("Minuten", it.min), innerRadius: .ratio(0.62), angularInset: 1.5)
                            .cornerRadius(4)
                            .foregroundStyle(Color(hex: it.act.color))
                    }
                    .frame(width: 136, height: 136)
                    .overlay {
                        VStack(spacing: 0) {
                            Text(Fmt.short(total)).font(.headline)
                            Text(centerLabel).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 7) {
                        ForEach(its.prefix(6)) { it in
                            HStack(spacing: 7) {
                                Circle().fill(Color(hex: it.act.color)).frame(width: 9, height: 9)
                                Text(it.act.name).font(.subheadline).lineLimit(1)
                                Spacer(minLength: 4)
                                Text(Fmt.short(it.min)).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                            }
                        }
                    }
                }
            }
        }
        .card()
    }

    private func barCard(title: String, buckets: [(String, Date, Date)], now: Date, showGoal: Bool) -> some View {
        var points: [BarPoint] = []
        for (label, s, e) in buckets {
            let ag = store.data.aggregate(from: s, to: e, now: now)
            for it in items(ag) { points.append(BarPoint(label: label, color: it.act.color, hours: it.min / 60)) }
        }
        let labels = buckets.map { $0.0 }
        let goalH = Double(store.data.settings.goalMin) / 60

        return VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            Chart {
                ForEach(points) { p in
                    BarMark(x: .value("Zeitraum", p.label), y: .value("Stunden", p.hours))
                        .foregroundStyle(Color(hex: p.color))
                        .cornerRadius(3)
                }
                if showGoal {
                    RuleMark(y: .value("Ziel", goalH))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        .foregroundStyle(Theme.accent)
                        .annotation(position: .top, alignment: .trailing) {
                            Text("Ziel").font(.caption2.weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                }
            }
            .chartXScale(domain: labels)
            .chartYAxis {
                AxisMarks { v in
                    AxisGridLine()
                    AxisValueLabel {
                        if let h = v.as(Double.self) { Text("\(h.formatted(.number.precision(.fractionLength(0...1))))h") }
                    }
                }
            }
            .frame(height: 200)
        }
        .card()
    }

    private func calendarCard(from a: Date, to b: Date, byDay: [Date: Double], now: Date) -> some View {
        let goal = Double(max(store.data.settings.goalMin, 1))
        let blanks = Cal.weekdayIndex(a)
        let days = Int((b.timeIntervalSince(a) / 86400).rounded())
        let today = Cal.sod(now)
        let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        return VStack(alignment: .leading, spacing: 10) {
            Text("Lernkalender").font(.headline)
            LazyVGrid(columns: cols, spacing: 6) {
                ForEach(Cal.weekdays, id: \.self) { Text($0).font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
                ForEach(0..<blanks, id: \.self) { _ in Color.clear.frame(height: 1) }
                ForEach(0..<days, id: \.self) { i in
                    let d = Cal.addDays(a, i)
                    let m = byDay[d] ?? 0
                    let p = min(m / goal, 1)
                    Button {
                        withAnimation { mode = .day; anchor = d }
                    } label: {
                        Text("\(Cal.cal.component(.day, from: d))")
                            .font(.footnote.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .aspectRatio(1, contentMode: .fit)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(m > 0 ? Theme.accent.opacity(0.18 + 0.82 * p) : Color.secondary.opacity(0.12))
                            )
                            .foregroundStyle(p > 0.45 ? Color.white : Color.primary)
                            .overlay {
                                if d == today {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.accent, lineWidth: 2)
                                }
                            }
                            .opacity(d > today ? 0.35 : 1)
                    }
                    .buttonStyle(.plain)
                }
            }
            Text("Je kräftiger, desto näher am Tagesziel (\(Fmt.dur(goal))).").font(.caption).foregroundStyle(.secondary)
        }
        .card()
    }

    /// Lernzeit pro Fach, als gestapelter Balken nach Art (Serie, Vorlesung, Übung …).
    private func subjectAnalysisCard(_ ag: Aggregate) -> some View {
        let data = store.data
        let acts = data.acts
        let rows: [(subject: String, total: Double, parts: [ActMinutes])] = ag.subjAct
            .map { s, byAct in
                let parts = byAct.filter { $0.value > 0.5 }
                    .map { ActMinutes(act: acts[$0.key] ?? .unknown, min: $0.value) }
                    .sorted { $0.min > $1.min }
                return (subject: s, total: parts.reduce(0) { $0 + $1.min }, parts: parts)
            }
            .filter { $0.total >= 1 }
            .sorted { $0.total > $1.total }
        let top = rows.first?.total ?? 1
        let all = max(rows.reduce(0) { $0 + $1.total }, 1)

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Fach-Analyse").font(.headline)
                Text("Lernzeit pro Fach, aufgeteilt nach Art").font(.caption).foregroundStyle(.secondary)
            }
            if rows.isEmpty {
                Text("Noch keine Lernzeit in diesem Zeitraum. Wähle beim Starten ein Fach aus.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.vertical, 12)
            }
            ForEach(rows, id: \.subject) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Circle().fill(Color(hex: data.subjectColor(row.subject))).frame(width: 10, height: 10)
                        Text(AppData.subjectName(row.subject)).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(Fmt.dur(row.total)) · \(Int((row.total / all * 100).rounded()))%")
                            .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    }
                    GeometryReader { geo in
                        HStack(spacing: 0) {
                            ForEach(row.parts) { p in
                                Rectangle().fill(Color(hex: p.act.color))
                                    .frame(width: geo.size.width * (row.total / top) * (p.min / row.total))
                            }
                        }
                        .clipShape(Capsule())
                    }
                    .frame(height: 8)
                    Text(row.parts.map { "\($0.act.emoji) \($0.act.name) \(Fmt.short($0.min))" }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .card()
    }

    private func breakdownCard(title: String, items: [ActMinutes]) -> some View {
        let total = items.reduce(0) { $0 + $1.min }
        let top = items.first?.min ?? 1
        return VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            if items.isEmpty {
                Text("Keine Daten in diesem Zeitraum").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 12)
            }
            ForEach(items) { it in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("\(it.act.emoji) \(it.act.name)")
                        Spacer()
                        Text("\(Fmt.dur(it.min)) · \(Int((it.min / max(total, 1) * 100).rounded()))%")
                            .foregroundStyle(.secondary).monospacedDigit()
                    }
                    .font(.subheadline)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.secondary.opacity(0.14))
                            Capsule().fill(Color(hex: it.act.color)).frame(width: geo.size.width * it.min / top)
                        }
                    }
                    .frame(height: 8)
                }
            }
        }
        .card()
    }

    @ViewBuilder
    private func insights(now: Date) -> some View {
        let data = store.data
        let st = data.streaks(now: now)
        let from30 = Cal.addDays(Cal.sod(now), -29), to = Cal.addDays(Cal.sod(now), 1)
        let last30 = data.aggregate(from: from30, to: to, now: now)
        let studySessions = data.sessions.filter { data.act(of: $0).study }
        let avg = studySessions.isEmpty ? 0 : studySessions.reduce(0) { $0 + $1.netMin } / Double(studySessions.count)
        let longest = studySessions.map(\.netMin).max() ?? 0
        let hours = data.hourDistribution(from: from30, to: to, now: now)
        let peak = hours.indices.max { hours[$0] < hours[$1] } ?? 0

        SectionHeader(title: "Insights")
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            KPITile(title: "🔥 Lern-Streak", value: "\(st.current) \(st.current == 1 ? "Tag" : "Tage")", detail: "Rekord: \(st.best)")
            KPITile(title: "Ø Session", value: Fmt.short(avg), detail: "Lernen")
            KPITile(title: "Längste Session", value: Fmt.short(longest), detail: "Lernen, gesamt")
            KPITile(title: "Letzte 30 Tage", value: Fmt.short(last30.study), detail: "Ø \(Fmt.short(last30.study / 30)) / Tag")
        }

        VStack(alignment: .leading, spacing: 8) {
            Text("Produktivste Uhrzeit").font(.headline)
            Text("Lernzeit nach Tageszeit, letzte 30 Tage" + (hours[peak] > 0 ? " · Peak \(peak)–\(peak + 1) Uhr" : ""))
                .font(.caption).foregroundStyle(.secondary)
            Chart(Array(hours.enumerated()), id: \.offset) { item in
                BarMark(x: .value("Stunde", item.offset), y: .value("Minuten", item.element))
                    .foregroundStyle(LinearGradient(colors: [Theme.accent, Theme.accent2], startPoint: .bottom, endPoint: .top))
                    .cornerRadius(2)
            }
            .chartXScale(domain: 0...23)
            .chartXAxis { AxisMarks(values: [0, 6, 12, 18, 23]) }
            .chartYAxis(.hidden)
            .frame(height: 110)
        }
        .card()
    }
}
