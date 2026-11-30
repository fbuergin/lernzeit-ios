import SwiftUI
import UIKit

enum Theme {
    static let accent = Color(hex: "#5E5CE6")
    static let accent2 = Color(hex: "#BF5AF2")
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(.sRGB,
                  red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255,
                  opacity: 1)
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func c(_ x: CGFloat) -> Int { Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", c(r), c(g), c(b))
    }
}

enum Fmt {
    static func dur(_ minutes: Double) -> String {
        let m = Int(minutes.rounded())
        if m < 60 { return "\(m) min" }
        let h = m / 60, r = m % 60
        return r == 0 ? "\(h) h" : "\(h) h \(r) min"
    }

    static func short(_ minutes: Double) -> String {
        let m = Int(minutes.rounded())
        if m < 60 { return "\(m)m" }
        return String(format: "%d:%02dh", m / 60, m % 60)
    }

    private static let clockF: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "de_DE"); f.dateFormat = "HH:mm"; return f
    }()
    static func clock(_ d: Date) -> String { clockF.string(from: d) }

    static func date(_ d: Date, _ template: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: d)
    }

    static func dayLabel(_ d: Date, now: Date = Date()) -> String {
        let day = Cal.sod(d), today = Cal.sod(now)
        if day == today { return "Heute" }
        if day == Cal.addDays(today, -1) { return "Gestern" }
        return date(d, "EEEEdMMMM")
    }

    static func isoDay(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
}

/// Live hochzählender Timer-Text (läuft auch im Widget / in der Dynamic Island ohne App).
func lzTimerText(start: Date, pausedAt: Date?) -> Text {
    Text(timerInterval: start...Date.distantFuture, pauseTime: pausedAt, countsDown: false, showsHours: true)
}
