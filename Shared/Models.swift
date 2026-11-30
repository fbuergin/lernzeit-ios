import Foundation

// Das Datenformat ist identisch mit dem JSON-Backup der Web-App,
// damit du deine bisherigen Daten direkt importieren kannst.

extension Date {
    var ms: Double { timeIntervalSince1970 * 1000 }
    init(ms: Double) { self.init(timeIntervalSince1970: ms / 1000) }
}

struct SubCategory: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var emoji: String
    var color: String

    init(id: String = UUID().uuidString, name: String, emoji: String, color: String) {
        self.id = id; self.name = name; self.emoji = emoji; self.color = color
    }

    enum CodingKeys: String, CodingKey { case id, name, emoji, color }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? ""
        color = try c.decodeIfPresent(String.self, forKey: .color) ?? "#5E5CE6"
    }
}

struct ActivityCategory: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var emoji: String
    var color: String
    var study: Bool
    var archived: Bool
    var subs: [SubCategory]
    /// Läuft automatisch, sobald kein anderer Block läuft (z. B. „Pause“).
    var idle: Bool

    init(id: String = UUID().uuidString, name: String, emoji: String, color: String,
         study: Bool, archived: Bool = false, subs: [SubCategory] = [], idle: Bool = false) {
        self.id = id; self.name = name; self.emoji = emoji; self.color = color
        self.study = study; self.archived = archived; self.subs = subs; self.idle = idle
    }

    enum CodingKeys: String, CodingKey { case id, name, emoji, color, study, archived, subs, idle }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "⭐️"
        color = try c.decodeIfPresent(String.self, forKey: .color) ?? "#5E5CE6"
        study = try c.decodeIfPresent(Bool.self, forKey: .study) ?? false
        archived = try c.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        subs = try c.decodeIfPresent([SubCategory].self, forKey: .subs) ?? []
        idle = try c.decodeIfPresent(Bool.self, forKey: .idle) ?? false
    }
}

struct Session: Codable, Identifiable, Hashable {
    var id: String
    var cat: String
    var sub: String?
    var subject: String?
    var start: Double      // Millisekunden seit 1970
    var end: Double
    var pauseMin: Double
    var note: String
    var isLive: Bool = false   // nur für die laufende Session, wird nicht gespeichert

    init(id: String = UUID().uuidString, cat: String, sub: String?, subject: String?,
         start: Double, end: Double, pauseMin: Double, note: String = "", isLive: Bool = false) {
        self.id = id; self.cat = cat; self.sub = sub; self.subject = subject
        self.start = start; self.end = end; self.pauseMin = pauseMin; self.note = note; self.isLive = isLive
    }

    enum CodingKeys: String, CodingKey { case id, cat, sub, subject, start, end, pauseMin, note }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        cat = try c.decode(String.self, forKey: .cat)
        sub = try c.decodeIfPresent(String.self, forKey: .sub)
        subject = try c.decodeIfPresent(String.self, forKey: .subject)
        start = try c.decode(Double.self, forKey: .start)
        end = try c.decode(Double.self, forKey: .end)
        pauseMin = try c.decodeIfPresent(Double.self, forKey: .pauseMin) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }

    var startDate: Date { Date(ms: start) }
    var endDate: Date { Date(ms: end) }
    var grossMin: Double { max(0, (end - start) / 60000) }
    var netMin: Double { max(0, grossMin - pauseMin) }
}

/// Abschnitt eines laufenden Blocks – bei jedem Fachwechsel beginnt ein neuer.
struct ActivePart: Codable, Hashable {
    var subject: String?
    var start: Double
    var pauseMs: Double

    init(subject: String?, start: Double, pauseMs: Double = 0) {
        self.subject = subject; self.start = start; self.pauseMs = pauseMs
    }

    enum CodingKeys: String, CodingKey { case subject, start, pauseMs }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subject = try c.decodeIfPresent(String.self, forKey: .subject)
        start = try c.decode(Double.self, forKey: .start)
        pauseMs = try c.decodeIfPresent(Double.self, forKey: .pauseMs) ?? 0
    }
}

/// Fertig berechneter Abschnitt (Start, Ende, gemessene Pause).
struct PartSpan: Hashable {
    var subject: String?
    var start: Double
    var end: Double
    var trackedMs: Double
    var grossMs: Double { max(0, end - start) }
    var netMin: Double { max(0, grossMs - trackedMs) / 60000 }
}

struct ActiveSession: Codable, Hashable {
    var id: String
    var cat: String
    var sub: String?
    var subject: String?         // Fach des aktuellen Abschnitts
    var start: Double
    var pauseMs: Double          // abgeschlossene Pausen (gesamt)
    var pausedAt: Double?        // gesetzt, solange gerade pausiert
    var parts: [ActivePart]

    init(id: String = UUID().uuidString, cat: String, sub: String?, subject: String? = nil,
         start: Double, pauseMs: Double = 0, pausedAt: Double? = nil, parts: [ActivePart]? = nil) {
        self.id = id; self.cat = cat; self.sub = sub; self.subject = subject
        self.start = start; self.pauseMs = pauseMs; self.pausedAt = pausedAt
        self.parts = parts ?? [ActivePart(subject: subject, start: start, pauseMs: pauseMs)]
    }

    enum CodingKeys: String, CodingKey { case id, cat, sub, subject, start, pauseMs, pausedAt, parts }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        cat = try c.decode(String.self, forKey: .cat)
        sub = try c.decodeIfPresent(String.self, forKey: .sub)
        subject = try c.decodeIfPresent(String.self, forKey: .subject)
        start = try c.decode(Double.self, forKey: .start)
        pauseMs = try c.decodeIfPresent(Double.self, forKey: .pauseMs) ?? 0
        pausedAt = try c.decodeIfPresent(Double.self, forKey: .pausedAt)
        let p = try c.decodeIfPresent([ActivePart].self, forKey: .parts) ?? []
        parts = p.isEmpty ? [ActivePart(subject: subject, start: start, pauseMs: pauseMs)] : p
    }

    func partSpans(end: Date) -> [PartSpan] {
        let curPause = pausedAt.map { max(0, end.ms - $0) } ?? 0
        return parts.enumerated().map { i, p in
            let last = i == parts.count - 1
            let pe = last ? end.ms : parts[i + 1].start
            return PartSpan(subject: p.subject, start: p.start, end: max(pe, p.start),
                            trackedMs: p.pauseMs + (last ? curPause : 0))
        }
    }

    var isPaused: Bool { pausedAt != nil }
    var startDate: Date { Date(ms: start) }
    var pausedDate: Date? { pausedAt.map { Date(ms: $0) } }
    /// Startzeit, verschoben um alle abgeschlossenen Pausen – für live laufende Timer-Texte.
    var effectiveStart: Date { Date(ms: start + pauseMs) }

    func totalPauseMs(at now: Date) -> Double {
        pauseMs + (pausedAt.map { max(0, now.ms - $0) } ?? 0)
    }
}

struct AppSettings: Codable, Hashable {
    var goalMin: Int = 240

    init(goalMin: Int = 240) { self.goalMin = goalMin }

    enum CodingKeys: String, CodingKey { case goalMin }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let i = try? c.decode(Int.self, forKey: .goalMin) { goalMin = i }
        else if let d = try? c.decode(Double.self, forKey: .goalMin) { goalMin = Int(d) }
        else { goalMin = 240 }
    }
}

struct AppData: Codable {
    var v: Int
    var settings: AppSettings
    var categories: [ActivityCategory]
    var subjects: [String]
    var sessions: [Session]
    var active: ActiveSession?

    init(v: Int = 1, settings: AppSettings = AppSettings(), categories: [ActivityCategory],
         subjects: [String] = [], sessions: [Session] = [], active: ActiveSession? = nil) {
        self.v = v; self.settings = settings; self.categories = categories
        self.subjects = subjects; self.sessions = sessions; self.active = active
    }

    enum CodingKeys: String, CodingKey { case v, settings, categories, subjects, sessions, active }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        v = (try? c.decode(Int.self, forKey: .v)) ?? 1
        settings = (try? c.decode(AppSettings.self, forKey: .settings)) ?? AppSettings()
        categories = try c.decodeIfPresent([ActivityCategory].self, forKey: .categories) ?? AppData.defaultCategories
        subjects = try c.decodeIfPresent([String].self, forKey: .subjects) ?? []
        sessions = try c.decodeIfPresent([Session].self, forKey: .sessions) ?? []
        active = try c.decodeIfPresent(ActiveSession.self, forKey: .active)
        migrate()
    }

    static let defaultSubjects = ["Mechanik", "EDMS", "Chemie", "Analysis", "Informatik"]
    static let uebungSub = SubCategory(id: "uebung", name: "Übungsstunde", emoji: "👥", color: "#30D158")
    static let pauseCategory = ActivityCategory(id: "pause", name: "Pause", emoji: "☕️", color: "#AC8E68",
                                                study: false, idle: true)

    static var defaultCategories: [ActivityCategory] {
        [
            ActivityCategory(id: "lernen", name: "Lernen", emoji: "📚", color: "#5E5CE6", study: true, subs: [
                SubCategory(id: "lernen", name: "Lernen", emoji: "📖", color: "#5E5CE6"),
                SubCategory(id: "serie", name: "Serie bearbeiten", emoji: "✍️", color: "#BF5AF2"),
                SubCategory(id: "vorlesung", name: "Vorlesung schauen", emoji: "🎧", color: "#32ADE6"),
                uebungSub
            ]),
            ActivityCategory(id: "hoersaal", name: "Vorlesung (Hörsaal)", emoji: "🏛️", color: "#FF9F0A", study: true),
            ActivityCategory(id: "gym", name: "Gym", emoji: "🏋️", color: "#FF375F", study: false),
            pauseCategory
        ]
    }

    static var defaults: AppData {
        AppData(v: 3, categories: defaultCategories, subjects: defaultSubjects)
    }

    /// Ältere Datenstände (v1) bekommen Übungsstunde + Standardfächer.
    mutating func migrate() {
        if v < 2 {
            if let i = categories.firstIndex(where: { $0.id == "lernen" }),
               !categories[i].subs.contains(where: { $0.id == AppData.uebungSub.id }) {
                categories[i].subs.append(AppData.uebungSub)
            }
            for s in AppData.defaultSubjects where !subjects.contains(s) { subjects.append(s) }
            v = 2
        }
        if v < 3 {
            if !categories.contains(where: { $0.idle }) { categories.append(AppData.pauseCategory) }
            v = 3
        }
    }

    /// Die Kategorie, die automatisch läuft, wenn nichts anderes läuft.
    var idleCategory: ActivityCategory? { categories.first { $0.idle && !$0.archived } }

    // MARK: Fächer

    static let noSubjectKey = "__none__"
    static let subjectPalette = ["#FF9F0A", "#30D158", "#32ADE6", "#BF5AF2", "#FF375F", "#5E5CE6", "#64D2FF", "#FFD60A", "#AC8E68"]

    func subjectColor(_ s: String?) -> String {
        guard let s = s, !s.isEmpty, s != AppData.noSubjectKey else { return "#8E8E93" }
        let i = subjects.firstIndex(of: s) ?? s.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return AppData.subjectPalette[i % AppData.subjectPalette.count]
    }

    static func subjectName(_ s: String?) -> String {
        guard let s = s, !s.isEmpty, s != noSubjectKey else { return "Ohne Fach" }
        return s
    }
}

// MARK: - Aktivitäten (Kategorie ohne Unterteilung oder Unterkategorie)

struct Act: Identifiable, Hashable {
    let key: String
    let cat: String
    let sub: String?
    let name: String
    let emoji: String
    let color: String
    let study: Bool
    let catName: String
    let archived: Bool
    var idle: Bool = false
    var id: String { key }

    static func key(_ cat: String, _ sub: String?) -> String {
        if let sub = sub, !sub.isEmpty { return cat + "/" + sub }
        return cat
    }

    static let unknown = Act(key: "?", cat: "?", sub: nil, name: "Gelöscht", emoji: "❔",
                             color: "#8E8E93", study: false, catName: "", archived: true)
}

struct TileGroup: Identifiable {
    let title: String
    let acts: [Act]
    var id: String { title }
}

extension AppData {
    var acts: [String: Act] {
        var map: [String: Act] = [:]
        for c in categories {
            map[c.id] = Act(key: c.id, cat: c.id, sub: nil, name: c.name, emoji: c.emoji, color: c.color,
                            study: c.study, catName: c.name, archived: c.archived, idle: c.idle)
            for s in c.subs {
                let k = Act.key(c.id, s.id)
                map[k] = Act(key: k, cat: c.id, sub: s.id, name: s.name,
                             emoji: s.emoji.isEmpty ? c.emoji : s.emoji,
                             color: s.color.isEmpty ? c.color : s.color,
                             study: c.study, catName: c.name, archived: c.archived, idle: c.idle)
            }
        }
        return map
    }

    func act(_ cat: String, _ sub: String?) -> Act {
        let m = acts
        return m[Act.key(cat, sub)] ?? m[cat] ?? .unknown
    }

    func act(of s: Session) -> Act { act(s.cat, s.sub) }

    var selectableActs: [Act] {
        let m = acts
        return categories.filter { !$0.archived }.flatMap { c -> [Act] in
            if c.subs.isEmpty { return [m[c.id]].compactMap { $0 } }
            return c.subs.compactMap { m[Act.key(c.id, $0.id)] }
        }
    }

    /// Kategorien mit Unterteilung bekommen eine eigene Gruppe, der Rest landet unter „Weitere“.
    var tileGroups: [TileGroup] {
        let m = acts
        var groups: [TileGroup] = []
        var rest: [Act] = []
        var restIndex: Int?
        for c in categories where !c.archived {
            if c.subs.isEmpty {
                if let a = m[c.id] { rest.append(a) }
                if restIndex == nil { restIndex = groups.count; groups.append(TileGroup(title: "Weitere", acts: [])) }
            } else {
                groups.append(TileGroup(title: c.name, acts: c.subs.compactMap { m[Act.key(c.id, $0.id)] }))
            }
        }
        if let i = restIndex { groups[i] = TileGroup(title: "Weitere", acts: rest) }
        return groups
    }
}
