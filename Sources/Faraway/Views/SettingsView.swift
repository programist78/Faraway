import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var store: SettingsStore
    @State private var intervalMinutes: Int
    @State private var durationSeconds: Int
    @State private var idleMinutes: Int
    @State private var showsTimingChoice = false

    init(model: AppModel) {
        self.model = model
        _store = ObservedObject(wrappedValue: model.settingsStore)
        _intervalMinutes = State(initialValue: model.settingsStore.settings.breakIntervalMinutes)
        _durationSeconds = State(initialValue: model.settingsStore.settings.breakDurationSeconds)
        _idleMinutes = State(initialValue: model.settingsStore.settings.idleThresholdMinutes)
    }

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }

            scheduleTab
                .tabItem { Label("Schedule", systemImage: "calendar") }

            experienceTab
                .tabItem { Label("Experience", systemImage: "sparkles") }

            privacyTab
                .tabItem { Label("Privacy", systemImage: "hand.raised.fill") }
        }
        .frame(width: 650, height: 520)
        .scenePadding()
        .confirmationDialog(
            "When should the new timing begin?",
            isPresented: $showsTimingChoice,
            titleVisibility: .visible
        ) {
            Button("Apply now and reset the timer") {
                model.applyTiming(
                    intervalMinutes: intervalMinutes,
                    durationSeconds: durationSeconds,
                    idleMinutes: idleMinutes,
                    applyNow: true
                )
            }
            Button("Apply after the next break") {
                model.applyTiming(
                    intervalMinutes: intervalMinutes,
                    durationSeconds: durationSeconds,
                    idleMinutes: idleMinutes,
                    applyNow: false
                )
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var generalTab: some View {
        Form {
            Section("Timing") {
                Stepper(value: $intervalMinutes, in: 5...180, step: 5) {
                    LabeledContent("Work interval", value: "\(intervalMinutes) minutes")
                }
                Stepper(value: $durationSeconds, in: 10...300, step: 5) {
                    LabeledContent("Break duration", value: "\(durationSeconds) seconds")
                }
                Stepper(value: $idleMinutes, in: 1...30) {
                    LabeledContent("Count inactivity as rest after", value: "\(idleMinutes) minutes")
                }

                HStack {
                    Spacer()
                    Button("Save Timing…") { showsTimingChoice = true }
                        .buttonStyle(.borderedProminent)
                }
            }

            Section("Startup") {
                Toggle("Open Faraway when I log in", isOn: Binding(
                    get: { store.settings.launchAtStartup },
                    set: { model.setLaunchAtStartup($0) }
                ))
                LabeledContent("Launch status", value: model.launchAtLoginService.statusMessage)
                    .foregroundStyle(.secondary)
                if let error = model.launchAtLoginService.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            Section {
                Button("Reset current timer") { model.resetTimer() }
            } footer: {
                Text("Resetting starts a fresh work interval using the saved timing.")
            }
        }
        .formStyle(.grouped)
    }

    private var scheduleTab: some View {
        Form {
            Section("Active hours") {
                Toggle("Use a work schedule", isOn: Binding(
                    get: { store.settings.workSchedule.isEnabled },
                    set: { value in store.update { $0.workSchedule.isEnabled = value } }
                ))

                HStack(spacing: 8) {
                    ForEach(weekdayChoices, id: \.value) { day in
                        Button(day.label) { toggleWeekday(day.value) }
                            .buttonStyle(.bordered)
                            .tint(store.settings.workSchedule.weekdays.contains(day.value) ? .accentColor : .secondary)
                            .accessibilityLabel(day.name)
                    }
                }
                .disabled(!store.settings.workSchedule.isEnabled)

                DatePicker(
                    "Start time",
                    selection: scheduleDateBinding(for: \WorkSchedule.startMinute),
                    displayedComponents: .hourAndMinute
                )
                .disabled(!store.settings.workSchedule.isEnabled)

                DatePicker(
                    "End time",
                    selection: scheduleDateBinding(for: \WorkSchedule.endMinute),
                    displayedComponents: .hourAndMinute
                )
                .disabled(!store.settings.workSchedule.isEnabled)
            }

            Section("Quick pause") {
                HStack {
                    Button("30 minutes") { model.pause(for: 30 * 60) }
                    Button("1 hour") { model.pause(for: 60 * 60) }
                    Button("Until tomorrow") { model.pauseUntilTomorrow() }
                    if model.isManuallyPaused {
                        Spacer()
                        Button("Resume") { model.resume() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var experienceTab: some View {
        Form {
            Section("When the camera is active") {
                Picker("Behavior", selection: Binding(
                    get: { store.settings.cameraBehavior },
                    set: { value in store.update { $0.cameraBehavior = value } }
                )) {
                    ForEach(CameraBehavior.allCases) { behavior in
                        Text(behavior.title).tag(behavior)
                    }
                }

                Text(store.settings.cameraBehavior.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Emergency skip") {
                Picker("Availability", selection: Binding(
                    get: { store.settings.skipMode },
                    set: { value in store.update { $0.skipMode = value } }
                )) {
                    ForEach(SkipMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Text(skipModeDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Look and sound") {
                Toggle("Play soft break sounds", isOn: Binding(
                    get: { store.settings.soundEnabled },
                    set: { value in store.update { $0.soundEnabled = value } }
                ))
                Toggle("Animate the breathing horizon", isOn: Binding(
                    get: { store.settings.animationEnabled },
                    set: { value in store.update { $0.animationEnabled = value } }
                ))
                Picker("Theme", selection: Binding(
                    get: { store.settings.theme },
                    set: { value in store.update { $0.theme = value } }
                )) {
                    ForEach(AppTheme.allCases) { theme in
                        Text(theme.title).tag(theme)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var privacyTab: some View {
        Form {
            Section("System signals") {
                PermissionRow(
                    icon: "video.fill",
                    title: "Camera usage state",
                    detail: "Faraway reads only whether a camera device is already in use. It never opens the camera or receives images.",
                    status: model.cameraStatus.displayName
                )
                PermissionRow(
                    icon: "cursorarrow.motionlines",
                    title: "User activity",
                    detail: "Only the elapsed time since the last mouse or keyboard event is used. Input contents and coordinates are never recorded.",
                    status: "Local only"
                )
                PermissionRow(
                    icon: "bell.fill",
                    title: "Notifications",
                    detail: "A system notification is sent whenever a break starts, even if macOS refuses to switch apps.",
                    status: model.notificationService.authorizationText
                )
                PermissionRow(
                    icon: "rectangle.on.rectangle.angled",
                    title: "Break overlay",
                    detail: "Non-activating panels stay above full-screen apps and across Spaces without reading or controlling their content.",
                    status: "Enabled"
                )
            }

            Section("Data") {
                Label("No account or cloud sync", systemImage: "person.crop.circle.badge.xmark")
                Label("No screenshots, audio, or camera frames", systemImage: "eye.slash.fill")
                Label("No analytics or third-party tracking", systemImage: "network.slash")
                Label("Statistics remain in local app preferences", systemImage: "internaldrive.fill")
            }

            Section {
                HStack {
                    Button("Request notification permission") {
                        model.notificationService.requestAuthorization()
                    }
                    Button("Open Notification Settings") {
                        model.notificationService.openSystemNotificationSettings()
                    }
                    Spacer()
                    Button("Send Test Notification") {
                        model.notificationService.sendTestNotice(soundEnabled: store.settings.soundEnabled)
                    }
                }
                Text(model.notificationService.lastDeliveryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var skipModeDescription: String {
        switch store.settings.skipMode {
        case .gentle: "The hold-to-skip control is available immediately."
        case .balanced: "Recommended. The control appears after 5 seconds."
        case .strict: "The control appears halfway through the break."
        }
    }

    private var weekdayChoices: [(value: Int, label: String, name: String)] {
        [
            (2, "M", "Monday"), (3, "T", "Tuesday"), (4, "W", "Wednesday"),
            (5, "T", "Thursday"), (6, "F", "Friday"), (7, "S", "Saturday"), (1, "S", "Sunday")
        ]
    }

    private func toggleWeekday(_ weekday: Int) {
        store.update { settings in
            if settings.workSchedule.weekdays.contains(weekday) {
                settings.workSchedule.weekdays.remove(weekday)
            } else {
                settings.workSchedule.weekdays.insert(weekday)
            }
        }
    }

    private func scheduleDateBinding(for keyPath: WritableKeyPath<WorkSchedule, Int>) -> Binding<Date> {
        Binding {
            let minutes = store.settings.workSchedule[keyPath: keyPath]
            return Calendar.current.startOfDay(for: Date()).addingTimeInterval(TimeInterval(minutes * 60))
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
            store.update { $0.workSchedule[keyPath: keyPath] = minutes }
        }
    }
}

private struct PermissionRow: View {
    let icon: String
    let title: String
    let detail: String
    let status: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.accentColor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    Text(status)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }
}
