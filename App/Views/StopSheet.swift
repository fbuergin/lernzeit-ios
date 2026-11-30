import SwiftUI

/// Fragt beim Beenden nach der Pausenzeit.
struct StopSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var end = Date()
    @State private var pause = 0
    @State private var subject: String?
    @State private var note = ""
    @State private var confirmDiscard = false
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            if let a = store.data.active {
                let act = store.data.act(a.cat, a.sub)
                let gross = max(0, end.timeIntervalSince(a.startDate) / 60)
                ScrollView {
                    VStack(spacing: 16) {
                        VStack(spacing: 4) {
                            Text("\(act.emoji) \(act.name) beenden").font(.title2.weight(.bold)).multilineTextAlignment(.center)
                            Text("\(Fmt.clock(a.startDate)) – \(Fmt.clock(end)) · \(Fmt.dur(gross)) gesamt")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(.top, 8)

                        if act.idle {
                            Text("Nach dem Beenden läuft nichts mehr, bis du einen neuen Block startest.")
                                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        } else {
                        Text("Wie lange hast du zwischendurch Pause gemacht?")
                            .font(.headline).multilineTextAlignment(.center)

                        HStack(spacing: 22) {
                            stepButton("minus") { pause = max(0, pause - 5) }
                            HStack(alignment: .firstTextBaseline, spacing: 3) {
                                Text("\(pause)").font(.system(size: 46, weight: .bold, design: .rounded)).monospacedDigit()
                                    .contentTransition(.numericText())
                                Text("min").font(.headline).foregroundStyle(.secondary)
                            }
                            .frame(minWidth: 120)
                            stepButton("plus") { pause = min(Int(gross), pause + 5) }
                        }

                        FlowLayout(spacing: 8) {
                            ForEach([0, 5, 10, 15, 20, 30, 45, 60].filter { Double($0) <= gross }, id: \.self) { q in
                                Chip(title: "\(q)", selected: pause == q) { withAnimation { pause = q } }
                            }
                        }

                        Text("Netto \(act.study ? "gelernt" : "erfasst"): **\(Fmt.dur(gross - Double(pause)))**")
                            .foregroundStyle(.secondary)
                        }

                        let spans = a.partSpans(end: end)
                        if spans.count > 1 {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionHeader(title: "Abschnitte")
                                PartsLine(spans: spans, data: store.data, showTimes: true)
                                Text("Die Pause wird anteilig auf die Abschnitte verteilt.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        if act.study && !store.data.subjects.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionHeader(title: spans.count > 1 ? "Fach (letzter Abschnitt)" : "Fach")
                                FlowLayout(spacing: 8) {
                                    ForEach(store.data.subjects, id: \.self) { s in
                                        Chip(title: s, selected: subject == s, color: Color(hex: store.data.subjectColor(s))) {
                                            subject = subject == s ? nil : s
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeader(title: "Notiz (optional)")
                            TextField("z. B. Blatt 5, Aufgabe 1–3", text: $note)
                                .padding(14)
                                .glassCard(radius: 16)
                        }

                        VStack(spacing: 10) {
                            Button {
                                store.finishActive(end: end, pauseMin: Double(pause), subject: subject, note: note)
                                dismiss()
                            } label: {
                                Text(store.pendingStartKey == nil ? "Speichern" : "Speichern & wechseln")
                                    .font(.headline).frame(maxWidth: .infinity)
                            }
                            .lzButton(prominent: true)

                            HStack(spacing: 10) {
                                Button { dismiss() } label: { Text("Weiterlaufen").frame(maxWidth: .infinity) }
                                    .lzButton()
                                Button(role: .destructive) { confirmDiscard = true } label: {
                                    Text("Verwerfen").frame(maxWidth: .infinity)
                                }
                                .lzButton(tint: .red)
                            }
                        }
                        .padding(.top, 6)
                    }
                    .padding(20)
                }
                .background(AppBackground())
                .onAppear {
                    guard !loaded else { return }
                    loaded = true
                    end = Date()
                    pause = Int((a.totalPauseMs(at: end) / 60000).rounded())
                    subject = a.subject
                }
                .confirmationDialog("Session verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                    Button("Verwerfen", role: .destructive) {
                        store.discardActive()
                        dismiss()
                    }
                }
            } else {
                Text("Keine laufende Session").foregroundStyle(.secondary)
                    .onAppear { dismiss() }
            }
        }
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation { action() }
        } label: {
            Image(systemName: icon).font(.title2.weight(.semibold)).frame(width: 54, height: 54)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.accent)
        .glassCard(radius: 27)
    }
}
