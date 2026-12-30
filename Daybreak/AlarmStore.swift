import AlarmKit
import Foundation
import SwiftUI
import Observation
import UIKit

@MainActor @Observable
final class AlarmStore {
    private(set) var alarms: [AlarmRecord] = []
    private(set) var authorization: AlarmManager.AuthorizationState = .notDetermined
    private(set) var busy = false
    private(set) var alertingIDs: Set<UUID> = []
    private(set) var countdownIDs: Set<UUID> = []
    var errorMessage: String?

    @ObservationIgnored private let manager = AlarmManager.shared
    @ObservationIgnored private let storageKey = "daybreak.alarms.v1"
    @ObservationIgnored private var videoOpenedDuringAlert: Set<UUID> = []
    @ObservationIgnored private var openingVideo = false

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([AlarmRecord].self, from: data) {
            alarms = decoded
        }
        authorization = manager.authorizationState
    }

    var sortedAlarms: [AlarmRecord] {
        alarms.sorted {
            ($0.hour, $0.minute, $0.id.uuidString) < ($1.hour, $1.minute, $1.id.uuidString)
        }
    }

    func nextAlarm(after date: Date) -> (alarm: AlarmRecord, date: Date)? {
        alarms.filter { $0.enabled && !countdownIDs.contains($0.id) && !alertingIDs.contains($0.id) }
            .compactMap { alarm -> (alarm: AlarmRecord, date: Date)? in
                guard let fire = alarm.nextFire(after: date) else { return nil }
                return (alarm, fire)
            }.min { $0.date < $1.date }
    }

    func refresh() {
        authorization = manager.authorizationState
        guard !busy else { return }
        // Do not mark alarms as disabled if reading the daemon fails.
        if authorization == .authorized, let live = try? manager.alarms { reconcile(live) }
    }

    func observeAlarms() async {
        refresh()
        for await _ in manager.alarmUpdates {
            if Task.isCancelled { break }
            // Re-read authoritative state, rather than applying a potentially stale event.
            refresh()
        }
    }

    func observeAuthorization() async {
        for await state in manager.authorizationUpdates {
            if Task.isCancelled { break }
            authorization = state
            if state == .authorized { refresh() }
        }
    }

    func requestAccess() async {
        do { try await authorize() }
        catch { errorMessage = error.localizedDescription }
    }

    private func authorize() async throws {
        authorization = manager.authorizationState
        if authorization == .notDetermined {
            authorization = try await manager.requestAuthorization()
        }
        guard authorization == .authorized else { throw StoreError.permission }
    }

    private func reconcile(_ live: [Alarm]) {
        let ids = Set(live.map(\.id))
        alertingIDs = Set(live.filter { $0.state == .alerting }.map(\.id))
        videoOpenedDuringAlert.formIntersection(alertingIDs)
        countdownIDs = Set(live.filter { ($0.state == .countdown || $0.state == .paused) }.map(\.id))
        var changed = false
        for index in alarms.indices {
            let registered = ids.contains(alarms[index].id)
            if alarms[index].enabled != registered {
                alarms[index].enabled = registered
                changed = true
            }
        }
        if changed { persist() }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(alarms) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func put(_ alarm: AlarmRecord) {
        if let index = alarms.firstIndex(where: { $0.id == alarm.id }) {
            alarms[index] = alarm
        } else { alarms.append(alarm) }
        persist()
    }

    private func cancelIfRegistered(_ id: UUID) throws {
        if try manager.alarms.contains(where: { $0.id == id }) {
            try manager.cancel(id: id)
        }
    }

    private func schedule(_ alarm: AlarmRecord) async throws {
        try await authorize()
        let title = LocalizedStringResource(stringLiteral: alarm.displayLabel)
        let snoozeButton = AlarmButton(text: "Snooze", textColor: .white, systemImageName: "zzz")
        let hasVideo = alarm.videoURL != nil
        let videoButton = AlarmButton(text: "Open video", textColor: .white, systemImageName: "play.rectangle.fill")
        // The explicit stop button initializer supports the original iOS 26 SDK.
        let alert = AlarmPresentation.Alert(
            title: title,
            stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill"),
            secondaryButton: hasVideo ? videoButton : (alarm.snooze ? snoozeButton : nil),
            secondaryButtonBehavior: hasVideo ? .custom : (alarm.snooze ? .countdown : nil)
        )
        let presentation = AlarmPresentation(
            alert: alert,
            countdown: alarm.snooze ? AlarmPresentation.Countdown(title: "Snoozed") : nil
        )
        let metadata = DaybreakAlarmMetadata(label: alarm.displayLabel, snoozeMinutes: alarm.snoozeMinutes)
        let attributes = AlarmAttributes(presentation: presentation, metadata: metadata, tintColor: .orange)
        let weekdays = RepeatDay.allCases.filter { alarm.days.contains($0) }.map(\.localeDay)
        let schedule: Alarm.Schedule = .relative(.init(
            time: .init(hour: alarm.hour, minute: alarm.minute),
            repeats: weekdays.isEmpty ? .never : .weekly(weekdays)
        ))
        let duration: Alarm.CountdownDuration? = alarm.snooze
            ? .init(preAlert: nil, postAlert: TimeInterval(alarm.snoozeMinutes * 60)) : nil
        let configuration = AlarmManager.AlarmConfiguration<DaybreakAlarmMetadata>(
            countdownDuration: duration, schedule: schedule, attributes: attributes,
            secondaryIntent: hasVideo ? OpenAlarmVideoIntent(alarmID: alarm.id) : nil,
            sound: .default
        )
        _ = try await manager.schedule(id: alarm.id, configuration: configuration)
    }

    /// Save an edit without leaving an old alarm scheduled at the wrong time.
    /// If an update fails after cancellation, attempt to restore the original.
    @discardableResult
    func save(_ draft: AlarmRecord) async -> Bool {
        guard !busy else { return false }
        busy = true
        defer { busy = false; refresh() }
        let original = alarms.first(where: { $0.id == draft.id })
        var removedOriginal = false
        do {
            if draft.enabled { try await authorize() }
            if original?.enabled == true {
                try cancelIfRegistered(draft.id)
                removedOriginal = true
            }
            if draft.enabled { try await schedule(draft) }
            put(draft)
            return true
        } catch {
            if removedOriginal, let original {
                do { try await schedule(original); put(original) }
                catch {
                    var disabled = original
                    disabled.enabled = false
                    put(disabled)
                    errorMessage = "The original alarm could not be restored. It is now off. Please enable it again."
                    return false
                }
            }
            errorMessage = error.localizedDescription
            return false
        }
    }

    func setEnabled(_ id: UUID, _ enabled: Bool) async {
        guard var updated = alarms.first(where: { $0.id == id }), updated.enabled != enabled else { return }
        updated.enabled = enabled
        _ = await save(updated)
    }

    func delete(_ id: UUID) async -> Bool {
        guard !busy else { return false }
        busy = true
        defer { busy = false; refresh() }
        do {
            if alarms.first(where: { $0.id == id })?.enabled == true { try cancelIfRegistered(id) }
            alarms.removeAll { $0.id == id }
            persist()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func stop(_ id: UUID) {
        do { try manager.stop(id: id); refresh() }
        catch { errorMessage = error.localizedDescription }
    }

    func snooze(_ id: UUID) {
        do { try manager.countdown(id: id); refresh() }
        catch { errorMessage = error.localizedDescription }
    }

    /// The OS custom action can wake the app, but opening a YouTube URL must
    /// happen while the app has a foreground scene.
    func enterForeground() {
        refresh()
        // Do not auto-launch for an alarm that was already ringing when the
        // foreground scene opened. Explicit system-button requests still work.
        videoOpenedDuringAlert.formUnion(alertingIDs)
        handleVideoRequests(allowAutomatic: false)
    }

    func handleVideoRequests(allowAutomatic: Bool) {
        guard UIApplication.shared.applicationState == .active,
              !openingVideo else { return }
        if let id = PendingAlarmVideo.take() {
            if let alarm = alarms.first(where: { $0.id == id }), alarm.videoURL != nil {
                openVideo(for: id, userInitiated: true)
                return
            }
        }
        guard allowAutomatic else { return }
        // Open at most once per alert cycle, even when returning from YouTube.
        if let alarm = sortedAlarms.first(where: {
            alertingIDs.contains($0.id) && $0.shouldAutoOpenVideo &&
            !videoOpenedDuringAlert.contains($0.id)
        }) {
            openVideo(for: alarm.id, userInitiated: false)
        }
    }

    func openVideo(for id: UUID, userInitiated: Bool = true) {
        guard !openingVideo,
              UIApplication.shared.applicationState == .active,
              let url = alarms.first(where: { $0.id == id })?.videoURL else { return }
        openingVideo = true
        if alertingIDs.contains(id) { videoOpenedDuringAlert.insert(id) }
        // Universal link opens the official YouTube app when available or the
        // website otherwise. iOS/YouTube controls whether playback starts.
        UIApplication.shared.open(url, options: [:]) { [weak self] success in
            Task { @MainActor in
                guard let self else { return }
                self.openingVideo = false
                if !success {
                    self.errorMessage = "The video could not be opened. Your native alarm is unchanged."
                    return
                }
                // A deliberate tap is a wake-up acknowledgement. A best-effort
                // automatic launch never silences the reliable native alarm.
                if userInitiated,
                   let live = try? self.manager.alarms,
                   live.contains(where: { $0.id == id && $0.state == .alerting }) {
                    self.stop(id)
                }
            }
        }
    }

    private enum StoreError: LocalizedError {
        case permission
        var errorDescription: String? {
            "Alarm access is off. Enable Daybreak’s alarm permission in Settings, then try again."
        }
    }
}
