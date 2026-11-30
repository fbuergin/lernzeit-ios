import Foundation
import SwiftUI
import WidgetKit

struct PickTarget: Identifiable, Equatable {
    let key: String
    var id: String { key }
}

@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published var data: AppData
    /// Öffnet den Beenden-Dialog (auch per Link aus Widget / Dynamic Island).
    @Published var stopRequested = false
    /// Wird nach dem Beenden automatisch gestartet (Wechsel zwischen Blöcken).
    @Published var pendingStartKey: String?
    /// Zeigt die Fachauswahl vor dem Start eines Lernblocks.
    @Published var pickerTarget: PickTarget?

    private init() {
        data = AppData.load() ?? .defaults
    }

    func reload() {
        if let d = AppData.load() { data = d }
    }

    func save() {
        try? data.write()
        WidgetCenter.shared.reloadAllTimelines()
        #if !WIDGET_EXTENSION
        LiveActivityManager.sync(with: data)
        #endif
    }

    // MARK: - Laufende Session

    func start(key: String, subject: String? = nil, now: Date = Date()) {
        guard let act = data.acts[key] else { return }
        if let a = data.active {
            if Act.key(a.cat, a.sub) == key { return }
            // Wechsel aus dem Widget: alten Block mit gemessener Pause abschließen
            commitActive(end: now, pauseMin: a.totalPauseMs(at: now) / 60000, subject: a.subject, note: "")
        }
        data.active = ActiveSession(cat: act.cat, sub: act.sub, subject: subject, start: now.ms)
        save()
    }

    /// Lern-Aktivitäten fragen vorher nach dem Fach, alles andere startet sofort.
    func requestStart(key: String) {
        guard let act = data.acts[key] else { return }
        if act.study && !data.subjects.isEmpty {
            pickerTarget = PickTarget(key: key)
        } else {
            start(key: key)
        }
    }

    func togglePause(now: Date = Date()) {
        guard var a = data.active else { return }
        if let p = a.pausedAt {
            let d = max(0, now.ms - p)
            a.pauseMs += d
            a.parts[a.parts.count - 1].pauseMs += d
            a.pausedAt = nil
        } else {
            a.pausedAt = now.ms
        }
        data.active = a
        save()
    }

    /// Fach mitten im Block wechseln → neuer Abschnitt, der Timer läuft weiter.
    func switchSubject(_ subject: String?, now: Date = Date()) {
        guard var a = data.active else { return }
        let last = a.parts.count - 1
        if a.parts[last].subject == subject { return }
        if now.ms - a.parts[last].start < 60000 {
            a.parts[last].subject = subject          // gerade erst gestartet → nur umbenennen
        } else {
            if let p = a.pausedAt {
                let d = max(0, now.ms - p)
                a.parts[last].pauseMs += d
                a.pauseMs += d
                a.pausedAt = now.ms
            }
            a.parts.append(ActivePart(subject: subject, start: now.ms))
        }
        a.subject = subject
        data.active = a
        save()
    }

    func finishActive(end: Date, pauseMin: Double, subject: String?, note: String) {
        let wasIdle = data.active.map { data.act($0.cat, $0.sub).idle } ?? false
        commitActive(end: end, pauseMin: pauseMin, subject: subject, note: note)
        // Nach einem normalen Block läuft automatisch die Pause weiter
        if pendingStartKey == nil && !wasIdle { startIdle(now: end) }
        save()
        if let next = pendingStartKey {
            pendingStartKey = nil
            // kurz warten, bis der Beenden-Dialog zu ist, sonst kollidieren die Sheets
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.requestStart(key: next)
            }
        }
    }

    /// Speichert jeden Abschnitt als eigene Session; die angegebene Pause wird anteilig verteilt.
    private func commitActive(end: Date, pauseMin: Double, subject: String?, note: String) {
        guard let a = data.active else { return }
        let isIdle = data.act(a.cat, a.sub).idle
        var spans = a.partSpans(end: end)
        spans[spans.count - 1].subject = subject
        let totalGross = max(spans.reduce(0) { $0 + $1.grossMs }, 1)
        let extra = max(0, pauseMin) * 60000 - spans.reduce(0) { $0 + $1.trackedMs }
        let cleanNote = note.trimmingCharacters(in: .whitespaces)
        for (i, p) in spans.enumerated() {
            if (spans.count > 1 || isIdle) && p.grossMs < 30000 { continue }   // winzige Abschnitte ignorieren
            let pause = min(max(p.trackedMs + extra * p.grossMs / totalGross, 0), p.grossMs)
            data.sessions.append(Session(id: i == 0 ? a.id : UUID().uuidString, cat: a.cat, sub: a.sub,
                                         subject: p.subject, start: p.start, end: p.end,
                                         pauseMin: pause / 60000, note: cleanNote))
        }
        data.active = nil
    }

    func discardActive() {
        let wasIdle = data.active.map { data.act($0.cat, $0.sub).idle } ?? false
        data.active = nil
        pendingStartKey = nil
        if !wasIdle { startIdle() }
        save()
    }

    /// Startet die Pause-Kategorie, wenn gerade nichts läuft (ohne zu speichern).
    private func startIdle(now: Date = Date()) {
        guard data.active == nil, let c = data.idleCategory else { return }
        data.active = ActiveSession(cat: c.id, sub: nil, start: now.ms)
    }

    // MARK: - Sessions

    func upsert(_ s: Session) {
        if let i = data.sessions.firstIndex(where: { $0.id == s.id }) { data.sessions[i] = s }
        else { data.sessions.append(s) }
        save()
    }

    func deleteSession(id: String) {
        data.sessions.removeAll { $0.id == id }
        save()
    }

    // MARK: - Kategorien & Fächer

    func upsertCategory(_ c: ActivityCategory) {
        var c = c
        c.name = c.name.trimmingCharacters(in: .whitespaces)
        c.subs = c.subs.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        if c.emoji.isEmpty { c.emoji = "⭐️" }
        if c.idle {   // nur eine Kategorie darf automatisch laufen
            for i in data.categories.indices where data.categories[i].id != c.id { data.categories[i].idle = false }
        }
        if let i = data.categories.firstIndex(where: { $0.id == c.id }) { data.categories[i] = c }
        else { data.categories.append(c) }
        save()
    }

    func isCategoryUsed(_ id: String) -> Bool { data.sessions.contains { $0.cat == id } }

    /// Benutzte Kategorien werden archiviert (Statistik bleibt), unbenutzte gelöscht.
    func archiveOrDeleteCategory(_ id: String) {
        if data.active?.cat == id { return }
        if isCategoryUsed(id), let i = data.categories.firstIndex(where: { $0.id == id }) {
            data.categories[i].archived.toggle()
        } else {
            data.categories.removeAll { $0.id == id }
        }
        save()
    }

    func addSubject(_ s: String) {
        let s = s.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty, !data.subjects.contains(s) else { return }
        data.subjects.append(s)
        save()
    }

    func removeSubjects(at offsets: IndexSet) {
        data.subjects.remove(atOffsets: offsets)
        save()
    }

    func setGoal(_ minutes: Int) {
        data.settings.goalMin = min(max(minutes, 15), 16 * 60)
        save()
    }

    func replaceAll(_ d: AppData) {
        data = d
        data.migrate()
        save()
    }

    func resetAll() {
        data = .defaults
        save()
    }
}
