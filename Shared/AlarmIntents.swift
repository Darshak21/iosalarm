import AlarmKit
import AppIntents
import Foundation

struct StopDaybreakAlarmIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop alarm"
    static var description = IntentDescription("Stops the current Daybreak alarm or snooze countdown.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Alarm ID") var alarmID: String

    init() {}
    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: alarmID) else { return .result() }
        try AlarmManager.shared.stop(id: id)
        return .result()
    }
}
