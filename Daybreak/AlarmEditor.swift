import SwiftUI

struct AlarmEditor: View {
    let store: AlarmStore
    @State private var draft: AlarmRecord
    @State private var time: Date
    @State private var videoLink: String
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss
    @FocusState private var labelFocused: Bool

    init(store: AlarmStore, initial: AlarmRecord) {
        self.store = store
        _draft = State(initialValue: initial)
        _time = State(initialValue: initial.clockDate)
        _videoLink = State(initialValue: initial.youtubeLink ?? "")
    }

    private var exists: Bool { store.alarms.contains { $0.id == draft.id } }
    private var hasVideoInput: Bool { !videoLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var validVideoURL: URL? { YouTubeLink.canonicalURL(videoLink) }
    private var validVideoInput: Bool { !hasVideoInput || validVideoURL != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    DatePicker("Alarm time", selection: $time, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .datePickerStyle(.wheel)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Alarm time")
                        .panel(4)
                    labelSection
                    repeatSection
                    videoSection
                    snoozeSection
                    Toggle("Enabled", isOn: $draft.enabled)
                        .tint(Theme.accent)
                        .panel()
                    if exists {
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Delete alarm", systemImage: "trash")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.red)
                        .padding(.top, 2)
                    }
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PrimaryButton(title: exists ? "Save changes" : "Create alarm", loading: store.busy) {
                    labelFocused = false
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
                    draft.hour = parts.hour ?? 7
                    draft.minute = parts.minute ?? 0
                    draft.label = draft.displayLabel
                    guard validVideoInput else { return }
                    draft.youtubeLink = validVideoURL?.absoluteString
                    if draft.youtubeLink == nil { draft.autoOpenYouTube = nil }
                    Task { if await store.save(draft) { dismiss() } }
                }
                .disabled(!validVideoInput || store.busy)
                .opacity(validVideoInput ? 1 : 0.5)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .background(Theme.background)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(exists ? "Edit alarm" : "New alarm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(store.busy)
                }
            }
            .interactiveDismissDisabled(store.busy)
            .confirmationDialog("Delete this alarm?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete alarm", role: .destructive) {
                    Task { if await store.delete(draft.id) { dismiss() } }
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Alarm could not be updated", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: { Text(store.errorMessage ?? "") }
        }
    }

    private var labelSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Label").font(.headline)
            TextField("Alarm name", text: $draft.label)
                .focused($labelFocused)
                .submitLabel(.done)
                .onSubmit { labelFocused = false }
                .onChange(of: draft.label) { _, name in
                    if name.count > 60 { draft.label = String(name.prefix(60)) }
                }
                .padding(14)
                .background(Theme.inset, in: RoundedRectangle(cornerRadius: 14))
        }
        .panel()
    }

    private var repeatSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Repeat").font(.headline)
                Spacer()
                Text(draft.repeatDescription)
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.trailing)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 6)], spacing: 8) {
                ForEach(RepeatDay.allCases) { day in
                    let selected = draft.days.contains(day)
                    Button {
                        if selected { draft.days.remove(day) } else { draft.days.insert(day) }
                    } label: {
                        Text(day.shortName)
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(selected ? Theme.background : Theme.text)
                            .background(selected ? Theme.accent : Theme.inset, in: RoundedRectangle(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(day.longName)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            HStack(spacing: 8) {
                repeatPreset("Once", days: [])
                repeatPreset("Weekdays", days: Set([.monday, .tuesday, .wednesday, .thursday, .friday]))
                repeatPreset("Daily", days: Set(RepeatDay.allCases))
            }
        }
        .panel()
    }

    private func repeatPreset(_ title: String, days: Set<RepeatDay>) -> some View {
        let selected = draft.days == days
        return Button {
            draft.days = days
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? Theme.accent : Theme.secondary)
                .background(Theme.inset, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var videoSection: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 9) {
                Image(systemName: "play.rectangle.fill")
                    .foregroundStyle(.red)
                Text("YouTube video").font(.headline)
                Spacer()
                if validVideoURL != nil {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .accessibilityLabel("Valid YouTube link")
                }
            }
            TextField("Paste YouTube video link", text: $videoLink)
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(14)
                .background(Theme.inset, in: RoundedRectangle(cornerRadius: 14))
            if hasVideoInput && validVideoURL == nil {
                Text("Enter a valid HTTPS YouTube video, Shorts or live-stream link.")
                    .font(.caption).foregroundStyle(.red)
            } else if let url = validVideoURL {
                HStack {
                    Link(destination: url) {
                        Label("Test video", systemImage: "arrow.up.right.square")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    Spacer()
                    Button("Remove", role: .destructive) {
                        videoLink = ""
                        draft.autoOpenYouTube = nil
                    }
                    .font(.subheadline)
                    .frame(minHeight: 44)
                }
                Divider()
                Toggle("Auto-open while Daybreak is active", isOn: Binding(
                    get: { draft.autoOpenYouTube ?? true },
                    set: { draft.autoOpenYouTube = $0 }
                ))
                .tint(Theme.accent)
                .font(.subheadline.weight(.medium))
                Text("When locked or in another app, the native alarm rings. Tap Open video to launch YouTube. Playback may require you to tap Play. Internet access is required.")
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
            } else {
                Text("Optional. Link a video to open when this alarm rings.")
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .panel()
    }

    private var snoozeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Snooze", isOn: $draft.snooze)
                .font(.headline)
                .tint(Theme.accent)
            if draft.snooze {
                if validVideoURL != nil {
                    Text("For video alarms, Snooze is available inside Daybreak; the system alert uses its secondary action to open the video.")
                        .font(.caption).foregroundStyle(Theme.secondary)
                }
                Divider()
                HStack {
                    Text("Duration").font(.subheadline)
                    Spacer()
                    Picker("Snooze duration", selection: $draft.snoozeMinutes) {
                        ForEach([5, 9, 10, 15], id: \.self) { minutes in
                            Text("\(minutes) minutes").tag(minutes)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
        .panel()
    }
}
