import SwiftUI
import UIKit
import AlarmKit

struct AlarmHome: View {
    let store: AlarmStore
    @Environment(\.openURL) private var openURL
    @State private var editor: AlarmRecord?
    @State private var settingsPresented = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    NextAlarmCard(next: store.authorization == .authorized
                                  ? store.nextAlarm(after: context.date) : nil,
                                  now: context.date,
                                  accessGranted: store.authorization == .authorized)
                }
                if store.authorization == .denied { permissionBanner }
                alarmList
                if store.alarms.isEmpty { suggestions }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 20)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PrimaryButton(title: "New alarm", symbol: "plus") { editor = AlarmRecord() }
                .disabled(store.busy)
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .background(Theme.background)
        }
        .sheet(item: $editor) { draft in
            AlarmEditor(store: store, initial: draft)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $settingsPresented) {
            SettingsSheet(store: store)
                .presentationDragIndicator(.visible)
        }
        .alert("Alarm could not be updated", isPresented: Binding(
            get: { editor == nil && !settingsPresented && store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .foregroundStyle(Theme.text)
    }

    private var header: some View {
        HStack(spacing: 12) {
            DaybreakMark()
            VStack(alignment: .leading, spacing: 2) {
                Text("Daybreak").font(.headline)
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
            Spacer()
            Button { settingsPresented = true } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 20, weight: .medium))
                    .frame(width: 46, height: 46)
                    .background(Theme.surface, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.line))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
    }

    private var permissionBanner: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Alarm access is off").font(.subheadline.bold())
                    Text("Enable alarms in Settings so your alarms can ring.")
                        .font(.caption).foregroundStyle(Theme.secondary)
                }
                Spacer()
                Image(systemName: "arrow.up.right").font(.caption.bold())
            }
            .panel()
        }
        .buttonStyle(.plain)
    }

    private var alarmList: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Your alarms").font(.title2.bold())
                Spacer()
                Text("\(store.alarms.filter(\.enabled).count) enabled")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
            }
            if store.alarms.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "alarm").font(.system(size: 30, weight: .light))
                        .foregroundStyle(Theme.accent)
                    Text("Ready when you are").font(.headline)
                    Text("Create an alarm to start your day on time.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .panel()
            } else {
                ForEach(store.sortedAlarms) { alarm in
                    AlarmRow(alarm: alarm,
                             alerting: store.alertingIDs.contains(alarm.id),
                             snoozed: store.countdownIDs.contains(alarm.id),
                             authorized: store.authorization == .authorized,
                             busy: store.busy,
                             edit: { editor = alarm },
                             toggle: { enabled in Task { await store.setEnabled(alarm.id, enabled) } },
                             stop: { store.stop(alarm.id) },
                             snooze: { store.snooze(alarm.id) },
                             playVideo: alarm.videoURL != nil ? { store.openVideo(for: alarm.id) } : nil)
                }
            }
        }
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick start").font(.headline)
            Button {
                editor = AlarmRecord(hour: 6, minute: 30, label: "Morning routine",
                                     days: Set([.monday, .tuesday, .wednesday, .thursday, .friday]))
            } label: {
                preset("Morning routine", detail: "Weekdays · 6:30 AM", symbol: "sun.horizon")
            }
            .buttonStyle(.plain)
            Button {
                editor = AlarmRecord(hour: 8, minute: 0, label: "Weekend",
                                     days: Set([.saturday, .sunday]))
            } label: {
                preset("Weekend", detail: "Sat & Sun · 8:00 AM", symbol: "cup.and.saucer")
            }
            .buttonStyle(.plain)
        }
    }

    private func preset(_ title: String, detail: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Theme.inset, in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.bold())
                Text(detail).font(.caption).foregroundStyle(Theme.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Theme.secondary)
        }
        .panel(12)
    }
}

struct NextAlarmCard: View {
    let next: (alarm: AlarmRecord, date: Date)?
    let now: Date
    let accessGranted: Bool

    private func remaining(_ date: Date) -> String {
        let total = max(1, Int(ceil(date.timeIntervalSince(now) / 60)))
        let d = total / 1440, h = (total % 1440) / 60, m = total % 60
        if d > 0 { return "In \(d)d \(h)h" }
        if h > 0 { return "In \(h)h \(m)m" }
        return "In \(m)m"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 7) {
                Image(systemName: "alarm.fill").foregroundStyle(Theme.accent)
                Text("NEXT ALARM").font(.caption.weight(.semibold)).tracking(1.4)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.secondary)

            if let next {
                VStack(alignment: .leading, spacing: 7) {
                    Text(next.alarm.timeText)
                        .font(.system(.largeTitle, design: .rounded, weight: .medium))
                        .monospacedDigit()
                        .accessibilityLabel("Next alarm at \(next.alarm.timeText)")
                    Text(next.alarm.displayLabel).font(.headline)
                }
                HStack(spacing: 8) {
                    Text(next.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                        .font(.subheadline)
                    Circle().fill(Theme.accent).frame(width: 4, height: 4)
                    Text(remaining(next.date)).font(.subheadline.weight(.medium)).foregroundStyle(Theme.accent)
                }
                .foregroundStyle(Theme.secondary)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    Text(accessGranted ? "No alarms set" : "Make mornings yours")
                        .font(.system(.title, design: .rounded, weight: .semibold))
                    Text(accessGranted ? "Turn on an alarm to see when it rings." : "Set your first alarm to get started.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
        .padding(23)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .trailing) {
                RoundedRectangle(cornerRadius: 28)
                    .fill(LinearGradient(colors: [Theme.surface, Color(red: 0.20, green: 0.13, blue: 0.10)], startPoint: .leading, endPoint: .trailing))
                Image(systemName: "sun.horizon")
                    .font(.system(size: 120, weight: .ultraLight))
                    .foregroundStyle(Theme.accent.opacity(0.16))
                    .padding(.trailing, 5)
                    .accessibilityHidden(true)
                RoundedRectangle(cornerRadius: 28).strokeBorder(Theme.accent.opacity(0.15))
            }
        }
    }
}

struct AlarmRow: View {
    let alarm: AlarmRecord
    let alerting: Bool
    let snoozed: Bool
    let authorized: Bool
    let busy: Bool
    let edit: () -> Void
    let toggle: (Bool) -> Void
    let stop: () -> Void
    let snooze: () -> Void
    var playVideo: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Button(action: edit) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(alarm.timeText)
                            .font(.system(.title, design: .rounded, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(alarm.enabled && authorized ? Theme.text : Theme.secondary)
                        Text(alarm.displayLabel)
                            .font(.subheadline.weight(.semibold))
                        Text(alarm.repeatDescription)
                            .font(.caption)
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if alarm.videoURL != nil {
                            Label("YouTube video", systemImage: "play.rectangle.fill")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Edit \(alarm.displayLabel), \(alarm.timeText), \(alarm.repeatDescription)")
                .disabled(busy)
                Toggle("Alarm enabled", isOn: Binding(get: { alarm.enabled }, set: toggle))
                    .labelsHidden()
                    .tint(Theme.accent)
                    .disabled(busy)
                    .accessibilityLabel("\(alarm.displayLabel) enabled")
            }
            if alerting, let playVideo {
                Button(action: playVideo) {
                    Label("Open video", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(Theme.background)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 13))
                }
                .buttonStyle(.plain)
            }
            if alerting || snoozed {
                HStack(spacing: 10) {
                    Image(systemName: alerting ? "bell.badge.fill" : "zzz")
                        .foregroundStyle(Theme.accent)
                    Text(alerting ? "Ringing" : "Snoozed")
                        .font(.caption.bold())
                    Spacer()
                    if alerting && alarm.snooze {
                        Button("Snooze", action: snooze)
                            .font(.subheadline.bold())
                            .frame(minHeight: 44)
                    }
                    Button("Stop", role: .destructive, action: stop)
                        .font(.subheadline.bold())
                        .frame(minHeight: 44)
                }
                .foregroundStyle(Theme.text)
            }
        }
        .panel(18)
    }
}

#Preview("Alarm dashboard components") {
    let alarm = AlarmRecord(hour: 6, minute: 30, label: "Morning routine",
                            days: [.monday, .tuesday, .wednesday, .thursday, .friday])
    ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            NextAlarmCard(next: (alarm, Date.now.addingTimeInterval(3600 * 8)),
                          now: .now, accessGranted: true)
            Text("Your alarms").font(.title2.bold())
            AlarmRow(alarm: alarm, alerting: false, snoozed: false, authorized: true,
                     busy: false, edit: {}, toggle: { _ in }, stop: {}, snooze: {})
        }
        .padding(22)
    }
    .foregroundStyle(Theme.text)
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
