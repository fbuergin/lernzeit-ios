import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var store: Store
    @State private var days = 30
    @State private var editing: EditTarget?

    private struct DayGroup: Identifiable {
        let day: Date
        let sessions: [Session]
        var id: Date { day }
    }

    var body: some View {
        NavigationStack {
            let now = Date()
            let from = Cal.addDays(Cal.sod(now), -days + 1)
            let groups = makeGroups(now: now, from: from)

            List {
                if groups.isEmpty {
                    Text("Noch keine Sessions. Starte auf „Heute“ einen Block oder trage oben mit + etwas nach.")
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
                ForEach(groups) { g in
                    Section {
                        ForEach(g.sessions) { s in
                            Button {
                                if !s.isLive { editing = .session(s) }
                            } label: {
                                SessionRow(session: s, act: store.data.act(of: s))
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                if !s.isLive {
                                    Button(role: .destructive) { store.deleteSession(id: s.id) } label: {
                                        Label("Löschen", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    } header: {
                        let ag = store.data.aggregate(from: g.day, to: Cal.addDays(g.day, 1), now: now)
                        HStack {
                            Text(Fmt.dayLabel(g.day, now: now))
                            Spacer()
                            Text("📚 \(Fmt.short(ag.study)) · Σ \(Fmt.short(ag.total))").monospacedDigit()
                        }
                    }
                }
                if store.data.sessions.contains(where: { $0.startDate < from }) {
                    Button("Ältere laden") { days += 30 }
                        .frame(maxWidth: .infinity)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("Verlauf")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editing = .new } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $editing) { target in
                EditSessionView(target: target).environmentObject(store)
            }
        }
    }

    private func makeGroups(now: Date, from: Date) -> [DayGroup] {
        let list = store.data.allSessions(now: now)
            .filter { $0.end > from.ms }
            .sorted { $0.start > $1.start }
        let dict = Dictionary(grouping: list) { Cal.sod($0.startDate) }
        return dict.keys.sorted(by: >).map { DayGroup(day: $0, sessions: dict[$0] ?? []) }
    }
}
