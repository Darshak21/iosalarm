import AlarmKit
import Foundation

/// Same Codable type in both targets; AlarmKit passes it to the Live Activity.
struct DaybreakAlarmMetadata: AlarmMetadata {
    let label: String
    let snoozeMinutes: Int
}
