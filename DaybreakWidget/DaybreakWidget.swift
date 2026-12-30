import ActivityKit
import AlarmKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct DaybreakWidgetBundle: WidgetBundle {
    var body: some Widget { DaybreakAlarmLiveActivity() }
}

struct DaybreakAlarmLiveActivity: Widget {
    private let accent = Color(red: 1, green: 0.55, blue: 0.27)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<DaybreakAlarmMetadata>.self) { context in
            HStack(spacing: 13) {
                Image(systemName: "alarm.fill")
                    .font(.title2)
                    .foregroundStyle(accent)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 5) {
                    Text(context.attributes.metadata?.label ?? "Daybreak alarm")
                        .font(.headline)
                        .lineLimit(1)
                    stateLabel(context.state)
                    stateTime(context.state)
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 8)
                Button(intent: StopDaybreakAlarmIntent(alarmID: context.state.alarmID)) {
                    Image(systemName: "stop.fill")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(width: 44, height: 44)
                        .background(accent, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop alarm")
            }
            .padding(17)
            .activityBackgroundTint(Color(red: 0.09, green: 0.10, blue: 0.13))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "alarm.fill").foregroundStyle(accent)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Button(intent: StopDaybreakAlarmIntent(alarmID: context.state.alarmID)) {
                        Image(systemName: "stop.fill")
                            .foregroundStyle(.black)
                            .padding(10)
                            .background(accent, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Stop alarm")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.attributes.metadata?.label ?? "Alarm")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Spacer()
                        stateTime(context.state)
                            .font(.headline.monospacedDigit())
                    }
                }
            } compactLeading: {
                Image(systemName: "alarm.fill").foregroundStyle(accent)
            } compactTrailing: {
                stateTime(context.state)
                    .monospacedDigit()
                    .foregroundStyle(accent)
                    .frame(maxWidth: 62)
            } minimal: {
                Image(systemName: "alarm.fill").foregroundStyle(accent)
            }
            .keylineTint(accent)
        }
    }

    @ViewBuilder
    private func stateLabel(_ state: AlarmPresentationState) -> some View {
        switch state.mode {
        case .countdown: Text("Snoozed").font(.caption).foregroundStyle(.secondary)
        case .alert: Text("Alarm ringing").font(.caption).foregroundStyle(accent)
        case .paused: Text("Paused").font(.caption).foregroundStyle(.secondary)
        @unknown default: Text("Alarm").font(.caption)
        }
    }

    @ViewBuilder
    private func stateTime(_ state: AlarmPresentationState) -> some View {
        switch state.mode {
        case .countdown(let countdown):
            Text(timerInterval: min(countdown.startDate, countdown.fireDate)...countdown.fireDate, countsDown: true)
        case .alert:
            Text("Now")
        case .paused:
            Text("Paused")
        @unknown default:
            Text("Alarm")
        }
    }
}
