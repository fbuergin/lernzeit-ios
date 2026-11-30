import SwiftUI

struct TodayView: View {
    @EnvironmentObject var store: Store
    @State private var editing: EditTarget?

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 30)) { ctx in
                ScrollView {
                    content(now: ctx.date)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 30)
                }
            }
            .background(AppBackground())
            .navigationTitle("Heute")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editing = .new } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Session nachtragen")
                }
            }
            .sheet(item: $editing) { target in
                EditSessionView(target: target).environmentObject(store)
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: store.data.active?.id)
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let data = store.data
        let d0 = Cal.sod(now)
        let ag = data.aggregate(from: d0, to: Cal.addDays(d0, 1), now: now)
        let goal = Double(data.settings.goalMin)

        VStack(alignment: .leading, spacing: 14) {
            Text(Fmt.date(now, "EEEEdMMMM").uppercased())
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)

            if let a = data.active {
                ActiveCard(active: a, act: data.act(a.cat, a.sub), now: now)
            }

            // Tagesziel
            HStack(spacing: 18) {
                ZStack {
                    GoalRing(progress: goal > 0 ? ag.study / goal : 0)
                    Text("\(Int((goal > 0 ? ag.study / goal : 0) * 100))%").font(.title3.weight(.bold))
                }
                .frame(width: 92, height: 92)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Lernzeit heute").font(.footnote).foregroundStyle(.secondary)
                    Text(Fmt.dur(ag.study)).font(.title.weight(.bold))
                    HStack(spacing: 18) {
                        miniStat(Fmt.dur(goal), "Ziel")
                        miniStat(Fmt.dur(ag.total), "Gesamt")
                    }
                }
            }
            .card()

            // Start-Kacheln
            let runKey = data.active.map { Act.key($0.cat, $0.sub) }
            ForEach(data.tileGroups) { group in
                SectionHeader(title: group.title)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(group.acts) { act in
                        TileButton(act: act, minutes: ag.byAct[act.key] ?? 0, running: runKey == act.key) {
                            tap(act)
                        }
                    }
                }
            }

            SectionHeader(title: "Tagesverlauf")
            DayTimeline(data: data, day: now, now: now).card()

            let todays = data.allSessions(now: now)
                .filter { $0.end > d0.ms && $0.start < Cal.addDays(d0, 1).ms }
                .sorted { $0.start > $1.start }
            if !todays.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(todays.enumerated()), id: \.element.id) { i, s in
                        if i > 0 { Divider().padding(.leading, 66) }
                        Button {
                            if !s.isLive { editing = .session(s) }
                        } label: {
                            SessionRow(session: s, act: data.act(of: s)).padding(.horizontal, 16).padding(.vertical, 11)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .glassCard()
            }
        }
    }

    private func miniStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.subheadline.weight(.semibold))
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func tap(_ act: Act) {
        guard let a = store.data.active else {
            withAnimation(.spring) { store.requestStart(key: act.key) }
            return
        }
        let runningKey = Act.key(a.cat, a.sub)
        if runningKey != act.key && store.data.act(a.cat, a.sub).idle {
            // Pause läuft → wird beim Start automatisch gespeichert
            withAnimation(.spring) { store.requestStart(key: act.key) }
            return
        }
        if runningKey != act.key { store.pendingStartKey = act.key }
        store.stopRequested = true
    }
}

// MARK: - Kachel

struct TileButton: View {
    let act: Act
    let minutes: Double
    let running: Bool
    let action: () -> Void

    var body: some View {
        let color = Color(hex: act.color)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text(act.emoji).font(.system(size: 30))
                    Spacer()
                    Image(systemName: running ? "stop.fill" : "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(color))
                }
                Spacer(minLength: 10)
                Text(act.name).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                Text(running ? "läuft …" : (minutes >= 1 ? "\(Fmt.dur(minutes)) heute" : "Tippen zum Starten"))
                    .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .glassCard(radius: 22, tint: color)
            .overlay {
                if running {
                    RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(color, lineWidth: 2.5)
                }
            }
        }
        .buttonStyle(TilePressStyle())
    }
}

struct TilePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

// MARK: - Laufende Session

struct ActiveCard: View {
    @EnvironmentObject var store: Store
    let active: ActiveSession
    let act: Act
    let now: Date

    var body: some View {
        let color = Color(hex: act.color)
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(active.isPaused ? Color.orange : color)
                    .frame(width: 9, height: 9)
                    .phaseAnimator([1.0, 0.35]) { view, phase in
                        view.opacity(active.isPaused ? 1 : phase)
                    } animation: { _ in .easeInOut(duration: 0.9) }
                Text("\(active.isPaused ? "Pausiert" : "Läuft") · seit \(Fmt.clock(active.startDate))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Text("\(act.emoji) \(act.name)").font(.title3.weight(.bold))
                if let s = active.subject {
                    SubjectTag(name: s, colorHex: store.data.subjectColor(s))
                }
            }
            .padding(.top, 4)

            lzTimerText(start: active.effectiveStart, pausedAt: active.pausedDate)
                .font(.system(size: 62, weight: .light, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())

            let pause = active.totalPauseMs(at: now) / 60000
            Text(pause >= 1 ? "davon \(Fmt.dur(pause)) Pause" : "Netto-Zeit ohne Pausen")
                .font(.subheadline).foregroundStyle(.secondary)

            if act.study && !store.data.subjects.isEmpty {
                Text("FACH · TIPPEN ZUM WECHSELN")
                    .font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    .padding(.top, 8)
                FlowLayout(spacing: 8) {
                    ForEach(store.data.subjects, id: \.self) { s in
                        Chip(title: s, selected: active.subject == s, color: Color(hex: store.data.subjectColor(s))) {
                            withAnimation { store.switchSubject(active.subject == s ? nil : s) }
                        }
                    }
                }
                let spans = active.partSpans(end: now)
                if spans.count > 1 {
                    PartsLine(spans: spans, data: store.data)
                        .padding(.top, 4)
                }
            }

            HStack(spacing: 10) {
                if !act.idle {
                    Button {
                        withAnimation { store.togglePause() }
                    } label: {
                        Label(active.isPaused ? "Weiter" : "Pause", systemImage: active.isPaused ? "play.fill" : "pause.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .lzButton(tint: color)
                }

                Button {
                    store.pendingStartKey = nil
                    store.stopRequested = true
                } label: {
                    Label("Beenden", systemImage: "stop.fill").frame(maxWidth: .infinity)
                }
                .lzButton(prominent: true, tint: .red)
            }
            .padding(.top, 10)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .glassCard(radius: 28, tint: color)
    }
}
