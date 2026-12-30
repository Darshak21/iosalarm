import SwiftUI
import AppIntents
import Foundation

@main
struct DaybreakApp: App {
    @State private var store = AlarmStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            AlarmHome(store: store)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .task { await store.observeAlarms() }
                .task { await store.observeAuthorization() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        store.enterForeground()
                    }
                }
                .onChange(of: store.alertingIDs) { _, _ in
                    if scenePhase == .active {
                        store.handleVideoRequests(allowAutomatic: true)
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: PendingAlarmVideo.notification)) { _ in
                    if scenePhase == .active {
                        store.handleVideoRequests(allowAutomatic: false)
                    }
                }
                .task {
                    if scenePhase == .active {
                        store.enterForeground()
                    }
                }
        }
    }
}

/// A short-lived request from the system alarm's optional custom button.
/// The intent runs in the app and opens the app's foreground scene. It does
/// not play media in the background or bypass the device lock.
enum PendingAlarmVideo {
    static let key = "daybreak.pendingVideo.v1"
    static let notification = Notification.Name("DaybreakPendingAlarmVideo")

    static func request(_ id: UUID) {
        let payload: [String: Any] = ["id": id.uuidString, "time": Date().timeIntervalSince1970]
        UserDefaults.standard.set(payload, forKey: key)
        NotificationCenter.default.post(name: notification, object: nil)
    }

    static func take() -> UUID? {
        guard let value = UserDefaults.standard.dictionary(forKey: key) else { return nil }
        UserDefaults.standard.removeObject(forKey: key)
        guard let id = value["id"] as? String,
              let timestamp = value["time"] as? Double,
              abs(Date().timeIntervalSince1970 - timestamp) < 600 else { return nil }
        return UUID(uuidString: id)
    }
}

struct OpenAlarmVideoIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Open linked video"
    static var description = IntentDescription("Open Daybreak to launch the YouTube video linked to this alarm.")
    static var openAppWhenRun: Bool = true
    @Parameter(title: "Alarm ID") var alarmID: String

    init() {}
    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) {
            PendingAlarmVideo.request(id)
        }
        return .result()
    }
}
