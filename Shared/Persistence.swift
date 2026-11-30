import Foundation

/// Gemeinsamer Speicherort für App und Widget (App Group).
enum AppGroup {
    static let defaultID = "group.com.lernzeit.shared"

    /// AltStore/SideStore schreiben die umbenannte App-Group-ID in die Info.plist.
    static var id: String {
        if let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String],
           let first = groups.first { return first }
        return defaultID
    }

    static var sharedURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }

    /// true, wenn App und Widget dieselben Daten sehen.
    static var isShared: Bool { sharedURL != nil }

    static var containerURL: URL {
        sharedURL ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
}

extension AppData {
    static var fileURL: URL { AppGroup.containerURL.appendingPathComponent("lernzeit.json") }

    static func load() -> AppData? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(AppData.self, from: data)
    }

    func write() throws {
        let data = try JSONEncoder().encode(self)
        try data.write(to: AppData.fileURL, options: .atomic)
    }

    func exportJSON() -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? enc.encode(self)) ?? Data()
    }

    func exportCSV() -> Data {
        var rows = [["Datum", "Start", "Ende", "Kategorie", "Aktivität", "Fach", "Brutto (min)", "Pause (min)", "Netto (min)", "Notiz"]]
        for s in sessions.sorted(by: { $0.start < $1.start }) {
            let a = act(of: s)
            rows.append([Fmt.isoDay(s.startDate), Fmt.clock(s.startDate), Fmt.clock(s.endDate), a.catName, a.name,
                         s.subject ?? "", "\(Int(s.grossMin.rounded()))", "\(Int(s.pauseMin.rounded()))",
                         "\(Int(s.netMin.rounded()))", s.note])
        }
        let csv = rows.map { $0.map { "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }.joined(separator: ";") }
            .joined(separator: "\n")
        return Data(("\u{FEFF}" + csv).utf8)
    }
}
