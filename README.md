# Daybreak — native iPhone alarm app

Daybreak is an original SwiftUI alarm app with a warm orange/dark theme and system-managed scheduling through Apple's AlarmKit.

## Requirements

- Mac with Xcode 26 or later and the iOS 26 SDK.
- Physical iPhone running iOS 26 or later for alarm reliability tests.
- An Apple ID configured in Xcode for development signing.

## Open and run

1. Extract the ZIP.
2. Open `Daybreak.xcodeproj` in Xcode.
3. Select the **Daybreak** scheme.
4. Select the Daybreak app and DaybreakWidget targets, then **Signing & Capabilities**. Choose your team for each. The supplied bundle IDs (`com.techmates.daybreak` and `com.techmates.daybreak.widget`) are placeholders: replace them with unique IDs using a common prefix if Xcode requests it.
5. Connect and select your iPhone (enable Developer Mode if prompted). Press Run (⌘R).
6. Create an alarm at least two minutes in the future and grant permission when prompted. Lock the phone. When it rings, try Stop and Snooze.

## Features

- Home with the next scheduled alarm, estimated time remaining, alarm list, active status and quick-start templates.
- Add, edit, enable, disable and delete alarms.
- Native time wheel, descriptive labels, once-only or weekly repeat schedules.
- Select individual weekdays, weekdays or daily defaults.
- Optional 5, 9, 10 or 15 minute snooze using the system alarm.
- Ringing, stop and snooze controls in the app when the app is open; system alert otherwise.
- WidgetKit Live Activity displaying snooze countdowns on Lock Screen and Dynamic Island on supported models.
- Local persistence, automatic synchronization of alarm state, permission settings.
- No Daybreak sign-in, analytics, third-party SDK dependencies or backend. YouTube handoffs are external.
- Device locale controls the alarm time display, including 12-/24-hour format.

## Project layout

- `Daybreak/`: SwiftUI home, editor, settings, shared theme, model and alarm store.
- `Shared/`: AlarmKit metadata and Live Activity intent shared by both targets.
- `DaybreakWidget/`: WidgetKit Live Activity extension.
- `Tests/`: XCTest model tests.
- `Daybreak.xcodeproj/`: app, extension and unit-test targets, shared scheme and build settings.

## Validation

The source package was created in a Linux workspace without Xcode or the iOS SDK. Project references, plist/JSON/XML parsing and zip integrity are checked, but a native compilation, simulator run, and physical-device alarm test are **not** verified here.

Use ⌘U in Xcode to run the nine included model tests. These tests do not prove system alarm delivery; use the following manual test matrix on your real device.

| Test | Expected |
|---|---|
| First create / permissions granted | Alarm saves and appears enabled |
| Permission denied | Enabled alarm does not silently save; user sees an actionable error |
| Alarm scheduled at least 2 min ahead | System alarm fires at the selected time |
| Device locked, app closed | Authorized system alarm still fires |
| Focus / Silent Mode | AlarmKit controls its system-level alert; verify on device |
| One-time alarm stopped | Alarm becomes disabled after synchronization |
| Weekday recurring alarm stopped | Next scheduled occurrence remains enabled |
| Snooze | Alarm starts its selected post-alert countdown, then alerts again |
| Snooze with screen locked | Live Activity countdown appears and can be stopped |
| Turn off an alarm | System alarm is cancelled |
| Edit a scheduled alarm | New schedule replaces old, with no duplicate |
| Delete | Alarm disappears from list and is cancelled |
| Force quit and reopen | Persisted alarms and system state reconcile |
| Change device's time or time zone | Wall-clock schedule follows OS handling |
| VoiceOver / larger Dynamic Type | Controls have readable labels, comfortable tap areas |

The system default alarm sound is used. No custom audio files or tone selector are included. Daybreak does not modify alarms in Apple's built-in Clock app. It manages only alarms created by Daybreak. Actual timing and ringing are handled by the operating system after permission is granted.

## Apple SDK reference

- https://developer.apple.com/documentation/AlarmKit/scheduling-an-alarm-with-alarmkit
- https://developer.apple.com/documentation/alarmkit/alarmmanager
- https://developer.apple.com/documentation/bundleresources/information-property-list/nsalarmkitusagedescription

## Version 1.1 — YouTube video alarms

Add an optional **YouTube video** link in the alarm editor. Standard watch URLs, shortened share URLs, Shorts, and live URLs with valid video IDs are supported. Links are normalized; the video is neither downloaded nor stored locally.

- **Daybreak in the foreground:** after AlarmKit reports a new alert cycle, the app can attempt to open the official YouTube app or website automatically, if the per-alarm auto-open setting is enabled. This is best effort, and the native alarm stays active until stopped.
- **iPhone locked / app in background:** the native alarm rings. Tap the system **Open video** action, unlock if needed, and Daybreak will hand off the link to YouTube. A deliberate successful handoff acknowledges and stops an actively ringing native alarm if it has not already stopped.
- **YouTube:** playback may require a separate Play tap, network access, sign-in, or age/region checks. Daybreak cannot guarantee that an external video autoplays, especially from the Lock Screen. It does not bypass iOS or YouTube restrictions.
- **Snooze:** video alarms prioritize Open video in the system's single secondary button slot; snooze remains available from the ringing alarm row in Daybreak (if enabled). Alarms without a link retain the original snooze button.
- **Legacy storage:** previous alarms decode with no link and no changes to their behavior.

Additional device checks before using this as a wake-up alarm:

| Test | Expected |
|---|---|
| Add a valid video link and save | Linked alarm saves and shows a YouTube marker |
| Enter an invalid or non-YouTube link | Saving is blocked with inline validation |
| Test video | Official app or website opens; user can play it |
| Daybreak is active when alarm begins, auto-open on | A single best-effort link handoff; native sound remains until stopped |
| Auto-open off | Video opens only on user action |
| Device locked, tap Open video | Unlock if required; app receives the intent and hands off the link |
| No internet / unavailable video | No guaranteed playback; native alarm is still the original alert mechanism |
| Linked alarm with snooze on | Ringing row in Daybreak still offers snooze |
| Remove link and save | Regular alarm behavior returns |
| Reopen legacy alarms | Existing data survives the app upgrade |

Run the nine included XCTest model tests in Xcode.
