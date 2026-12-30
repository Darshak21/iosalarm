import SwiftUI
import UIKit
import AlarmKit

struct SettingsSheet: View {
    let store: AlarmStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(spacing: 13) {
                        DaybreakMark(size: 58)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Daybreak").font(.title2.bold())
                            Text("Version 1.1").font(.subheadline).foregroundStyle(Theme.secondary)
                        }
                        Spacer()
                    }
                    .panel()

                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Alarm permission").font(.headline)
                            Spacer()
                            Text(store.authorization == .authorized ? "Allowed" : "Not allowed")
                                .font(.caption.bold())
                                .foregroundStyle(store.authorization == .authorized ? .green : Theme.accent)
                        }
                        Text("Daybreak uses iOS alarms to ring even when the app is not open. You can manage access in Settings.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondary)
                        if store.authorization == .notDetermined {
                            PrimaryButton(title: "Allow alarms") { Task { await store.requestAccess() } }
                        } else {
                            Button {
                                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                            } label: {
                                Label("Open iOS Settings", systemImage: "arrow.up.right")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(minHeight: 44)
                            }
                        }
                    }
                    .panel()
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Privacy").font(.headline)
                        Text("Your alarms and video links are stored on this device. No Daybreak account or network access is required for ordinary alarms. YouTube links open YouTube, which requires internet access and follows its own privacy and playback rules.")
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                    .panel()
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Alarm permission", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: { Text(store.errorMessage ?? "") }
        }
    }
}
