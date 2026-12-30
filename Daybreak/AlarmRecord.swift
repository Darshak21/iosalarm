import Foundation

enum RepeatDay: Int, CaseIterable, Codable, Identifiable {
    // Foundation's Gregorian weekday indexing: Sunday = 1.
    case monday = 2, tuesday, wednesday, thursday, friday, saturday, sunday = 1
    var id: Int { rawValue }
    var shortName: String {
        ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][rawValue - 1]
    }
    var longName: String {
        ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][rawValue - 1]
    }
    var localeDay: Locale.Weekday {
        switch self {
        case .monday: .monday
        case .tuesday: .tuesday
        case .wednesday: .wednesday
        case .thursday: .thursday
        case .friday: .friday
        case .saturday: .saturday
        case .sunday: .sunday
        }
    }
}

struct AlarmRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    var hour = 7
    var minute = 0
    var label = "Wake up"
    var days: Set<RepeatDay> = []
    var snooze = true
    var snoozeMinutes = 9
    var enabled = true

    // Optional properties let alarms saved by version 1.0 decode unchanged.
    var youtubeLink: String? = nil
    var autoOpenYouTube: Bool? = nil

    var videoURL: URL? { YouTubeLink.canonicalURL(youtubeLink ?? "") }
    var shouldAutoOpenVideo: Bool { videoURL != nil && autoOpenYouTube != false }

    var displayLabel: String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Alarm" : trimmed
    }

    var repeatDescription: String {
        if days.isEmpty { return "Once" }
        if days.count == 7 { return "Every day" }
        if days == Set([.monday, .tuesday, .wednesday, .thursday, .friday]) { return "Weekdays" }
        if days == Set([.saturday, .sunday]) { return "Weekends" }
        return RepeatDay.allCases.filter { days.contains($0) }.map(\.shortName).joined(separator: ", ")
    }

    var clockDate: Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? .now
    }

    var timeText: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: clockDate)
    }

    /// Finds the next wall-clock occurrence, including when a skipped DST hour
    /// must be advanced to the next valid moment. The system owns actual scheduling.
    func nextFire(after now: Date = .now, calendar: Calendar = .current) -> Date? {
        let candidates: [DateComponents]
        if days.isEmpty {
            candidates = [DateComponents(hour: hour, minute: minute, second: 0)]
        } else {
            candidates = days.map {
                DateComponents(hour: hour, minute: minute, second: 0, weekday: $0.rawValue)
            }
        }
        return candidates.compactMap {
            calendar.nextDate(after: now, matching: $0, matchingPolicy: .nextTime,
                              repeatedTimePolicy: .first, direction: .forward)
        }.min()
    }
}

/// Accept only direct YouTube video links. Normalize them to a safe HTTPS
/// watch URL; no downloading, extraction, or third-party player is involved.
enum YouTubeLink {
    static func canonicalURL(_ input: String) -> URL? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "https",
              components.user == nil, components.password == nil, components.port == nil,
              let host = components.host?.lowercased() else { return nil }
        let parts = components.path.split(separator: "/").map(String.init)
        let videoID: String?
        if host == "youtu.be" {
            videoID = parts.count == 1 ? parts.first : nil
        } else if ["youtube.com", "www.youtube.com", "m.youtube.com"].contains(host) {
            if components.path == "/watch" {
                videoID = components.queryItems?.first(where: { $0.name == "v" })?.value
            } else if parts.count == 2, ["shorts", "live", "embed"].contains(parts[0]) {
                videoID = parts[1]
            } else { videoID = nil }
        } else { return nil }
        guard let videoID, videoID.utf8.count == 11,
              videoID.range(of: #"^[A-Za-z0-9_-]{11}$"#, options: .regularExpression) != nil else {
            return nil
        }
        var canonical = URLComponents()
        canonical.scheme = "https"
        canonical.host = "www.youtube.com"
        canonical.path = "/watch"
        canonical.queryItems = [URLQueryItem(name: "v", value: videoID)]
        return canonical.url
    }
}
