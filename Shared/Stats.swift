import Foundation

enum Cal {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "de_DE")
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }()

    static func sod(_ d: Date) -> Date { cal.startOfDay(for: d) }
    static func addDays(_ d: Date, _ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: d) ?? d }
    static func sow(_ d: Date) -> Date { cal.dateInterval(of: .weekOfYear, for: d)?.start ?? sod(d) }
    static func som(_ d: Date) -> Date { cal.dateInterval(of: .month, for: d)?.start ?? sod(d) }
    static func addMonths(_ d: Date, _ n: Int) -> Date { cal.date(byAdding: .month, value: n, to: som(d)) ?? d }
    /// Montag = 0 … Sonntag = 6
    static func weekdayIndex(_ d: Date) -> Int { (cal.component(.weekday, from: d) + 5) % 7 }
    static func weekOfYear(_ d: Date) -> Int { cal.component(.weekOfYear, from: d) }
    static let weekdays = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
}

struct Aggregate {
    var total = 0.0
    var study = 0.0
    var pause = 0.0
    var count = 0
    var longest = 0.0
    var byAct: [String: Double] = [:]
    var bySubject: [String: Double] = [:]
    /// Lernzeit: Fach → Aktivität → Minuten
    var subjAct: [String: [String: Double]] = [:]
}

extension AppData {
    /// Alle Sessions inklusive der gerade laufenden.
    func allSessions(now: Date = Date()) -> [Session] {
        var list = sessions
        if let a = active {
            for (i, p) in a.partSpans(end: now).enumerated() {
                list.append(Session(id: "\(a.id)#\(i)", cat: a.cat, sub: a.sub, subject: p.subject, start: p.start,
                                    end: p.end, pauseMin: p.trackedMs / 60000, note: "", isLive: true))
            }
        }
        return list
    }

    /// Netto-Minuten einer Session innerhalb [a, b). Pausen werden anteilig abgezogen.
    static func netIn(_ s: Session, _ a: Date, _ b: Date) -> Double {
        let gross = s.end - s.start
        guard gross > 0 else { return 0 }
        let ov = min(b.ms, s.end) - max(a.ms, s.start)
        guard ov > 0 else { return 0 }
        let net = max(0, gross - s.pauseMin * 60000)
        return ov * net / gross / 60000
    }

    func aggregate(from a: Date, to b: Date, now: Date = Date()) -> Aggregate {
        var r = Aggregate()
        let m = acts
        for s in allSessions(now: now) {
            if s.end <= a.ms || s.start >= b.ms { continue }
            let v = AppData.netIn(s, a, b)
            let act = m[Act.key(s.cat, s.sub)] ?? m[s.cat] ?? .unknown
            r.total += v
            if act.study {
                r.study += v
                let sk = (s.subject?.isEmpty == false) ? s.subject! : AppData.noSubjectKey
                r.subjAct[sk, default: [:]][act.key, default: 0] += v
            }
            r.byAct[act.key, default: 0] += v
            if let subj = s.subject, !subj.isEmpty { r.bySubject[subj, default: 0] += v }
            if s.start >= a.ms {
                r.count += 1
                r.pause += s.pauseMin
                r.longest = max(r.longest, s.netMin)
            }
        }
        return r
    }

    /// Lernminuten pro Kalendertag.
    func studyByDay(now: Date = Date()) -> [Date: Double] {
        var out: [Date: Double] = [:]
        let m = acts
        for s in allSessions(now: now) {
            let act = m[Act.key(s.cat, s.sub)] ?? m[s.cat] ?? .unknown
            guard act.study else { continue }
            var d = Cal.sod(s.startDate)
            while d.ms < s.end {
                let next = Cal.addDays(d, 1)
                let v = AppData.netIn(s, d, next)
                if v > 0 { out[d, default: 0] += v }
                d = next
            }
        }
        return out
    }

    func streaks(now: Date = Date()) -> (current: Int, best: Int) {
        let byDay = studyByDay(now: now)
        func has(_ d: Date) -> Bool { (byDay[d] ?? 0) >= 1 }
        var cur = 0
        var d = Cal.sod(now)
        if !has(d) { d = Cal.addDays(d, -1) }
        while has(d) { cur += 1; d = Cal.addDays(d, -1) }

        var best = 0, run = 0
        var prev: Date?
        for day in byDay.keys.filter({ has($0) }).sorted() {
            if let p = prev, Cal.addDays(p, 1) == day { run += 1 } else { run = 1 }
            best = max(best, run)
            prev = day
        }
        return (cur, best)
    }

    /// Lernminuten nach Uhrzeit (0–23).
    func hourDistribution(from a: Date, to b: Date, now: Date = Date()) -> [Double] {
        var hours = Array(repeating: 0.0, count: 24)
        let m = acts
        for s in allSessions(now: now) {
            let act = m[Act.key(s.cat, s.sub)] ?? m[s.cat] ?? .unknown
            guard act.study, s.end > a.ms, s.start < b.ms else { continue }
            var t = Date(ms: max(a.ms, s.start))
            let end = Date(ms: min(b.ms, s.end))
            while t < end {
                let hourStart = Cal.cal.dateInterval(of: .hour, for: t)?.start ?? t
                let hEnd = min(end, hourStart.addingTimeInterval(3600))
                hours[Cal.cal.component(.hour, from: t)] += AppData.netIn(s, t, hEnd)
                t = hEnd
            }
        }
        return hours
    }
}
