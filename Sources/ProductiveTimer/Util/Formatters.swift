import Foundation

extension String {
    /// Convert plain text (one line per bullet) into Productive's bullet-list HTML format.
    /// Empty input returns an empty string.
    func asProductiveBulletList() -> String {
        let lines = self
            .replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if lines.isEmpty { return "" }
        let items = lines.map { "<li><p>\($0.htmlEscaped)</p></li>" }.joined()
        return "<ul>\(items)</ul>"
    }

    fileprivate var htmlEscaped: String {
        self.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}

enum DurationParser {
    /// Parse a user-entered duration into whole minutes.
    /// Accepts: "30", "30m", "1h", "1h 30m", "1:30", "1.5h". Empty string → 0. Invalid → nil.
    static func parseMinutes(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces).lowercased()
        if trimmed.isEmpty { return 0 }

        if trimmed.contains(":") {
            let parts = trimmed.split(separator: ":")
            guard parts.count == 2,
                  let h = Int(parts[0]),
                  let m = Int(parts[1]) else { return nil }
            return h * 60 + m
        }

        // Match "<number><h>" and/or "<number><m>" (or just a bare number = minutes)
        var total = 0
        var matchedAny = false
        let scanner = Scanner(string: trimmed)
        scanner.charactersToBeSkipped = .whitespaces

        while !scanner.isAtEnd {
            guard let number = scanner.scanDouble() else { return nil }
            if scanner.scanString("h") != nil {
                total += Int((number * 60).rounded())
            } else if scanner.scanString("m") != nil {
                total += Int(number.rounded())
            } else if scanner.isAtEnd {
                // Bare trailing number — minutes
                total += Int(number.rounded())
            } else {
                return nil
            }
            matchedAny = true
        }
        return matchedAny ? max(0, total) : nil
    }
}

enum DurationFormatter {
    /// "1:23:45" for elapsed timer display.
    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    /// "1h 23m" for a duration stored in minutes.
    static func compact(minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 && m > 0 { return "\(h)h \(m)m" }
        if h > 0 { return "\(h)h" }
        return "\(m)m"
    }
}
