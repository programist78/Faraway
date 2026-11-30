import SwiftUI

private enum DashboardDestination: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case statistics = "Statistics"
    case privacy = "Privacy"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .overview: "circle.grid.2x2.fill"
        case .statistics: "chart.bar.fill"
        case .privacy: "hand.raised.fill"
        }
    }
}

struct DashboardView: View {
    @ObservedObject var model: AppModel
    @State private var selection = DashboardDestination.overview

    var body: some View {
        NavigationSplitView {
            List(DashboardDestination.allCases, selection: $selection) { destination in
                Label(destination.rawValue, systemImage: destination.systemImage)
                    .tag(destination)
            }
            .listStyle(.sidebar)
            .navigationTitle("Faraway")
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 5) {
                    Label(model.mode.displayName, systemImage: model.menuBarSymbol)
                        .font(.caption.weight(.medium))
                    Text("Next break in \(TimeText.countdown(model.nextCountdownSeconds))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            }
        } detail: {
            switch selection {
            case .overview:
                OverviewPage(model: model)
            case .statistics:
                StatisticsPage(store: model.statisticsStore)
            case .privacy:
                PrivacyPage(model: model)
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItemGroup {
                Button {
                    model.takeBreakNow()
                } label: {
                    Label("Take a Break", systemImage: "eye.fill")
                }

                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
    }
}

private struct OverviewPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var settingsStore: SettingsStore
    @ObservedObject private var statisticsStore: StatisticsStore

    init(model: AppModel) {
        self.model = model
        _settingsStore = ObservedObject(wrappedValue: model.settingsStore)
        _statisticsStore = ObservedObject(wrappedValue: model.statisticsStore)
    }

    var body: some View {
        ZStack {
            CalmBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text(greeting)
                                .font(.largeTitle.weight(.semibold))
                            Text("Protect your focus without forgetting your eyes.")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.68))
                        }
                        Spacer()
                        StatusPill(text: model.mode.displayName, systemImage: model.menuBarSymbol)
                    }

                    SurfaceCard {
                        HStack(spacing: 28) {
                            ZStack {
                                Circle()
                                    .stroke(.white.opacity(0.10), lineWidth: 10)
                                Circle()
                                    .trim(from: 0, to: workProgress)
                                    .stroke(
                                        AngularGradient(colors: [.mint, .cyan, .mint], center: .center),
                                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                                    )
                                    .rotationEffect(.degrees(-90))
                                VStack(spacing: 3) {
                                    Text(TimeText.countdown(model.nextCountdownSeconds))
                                        .font(.system(size: 38, weight: .medium, design: .rounded))
                                        .monospacedDigit()
                                    Text(model.mode == .deferred ? "until camera check" : "until your next break")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 190, height: 190)

                            VStack(alignment: .leading, spacing: 18) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("A calmer work rhythm")
                                        .font(.title2.weight(.semibold))
                                    Text(statusExplanation)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                HStack(spacing: 10) {
                                    Button {
                                        model.takeBreakNow()
                                    } label: {
                                        Label("Take a break now", systemImage: "play.fill")
                                    }
                                    .buttonStyle(.borderedProminent)

                                    Menu {
                                        Button("30 minutes") { model.pause(for: 30 * 60) }
                                        Button("1 hour") { model.pause(for: 60 * 60) }
                                        Button("Until tomorrow") { model.pauseUntilTomorrow() }
                                    } label: {
                                        Label("Pause", systemImage: "pause.fill")
                                    }
                                    .buttonStyle(.bordered)
                                }

                                Divider()

                                HStack(spacing: 24) {
                                    Label("\(settingsStore.settings.breakIntervalMinutes) min work", systemImage: "timer")
                                    Label("\(settingsStore.settings.breakDurationSeconds) sec break", systemImage: "eye")
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    HStack(spacing: 14) {
                        MetricCard(
                            value: "\(today.completedBreaks)",
                            label: "breaks today",
                            systemImage: "checkmark.circle.fill"
                        )
                        MetricCard(
                            value: TimeText.compactDuration(today.restSeconds),
                            label: "time rested",
                            systemImage: "leaf.fill",
                            tint: .cyan
                        )
                        MetricCard(
                            value: model.cameraStatus.displayName,
                            label: "camera status",
                            systemImage: model.cameraStatus.systemImage,
                            tint: model.cameraStatus.tint
                        )
                    }
                }
                .padding(28)
            }
        }
        .foregroundStyle(.white)
    }

    private var today: StatisticsSummary { statisticsStore.summary(forDays: 1) }

    private var workProgress: Double {
        if model.mode == .deferred {
            return 1 - Double(model.deferredRemainingSeconds) / Double(BreakTimingPolicy.deferredCheckSeconds)
        }
        let total = max(1, settingsStore.settings.breakIntervalMinutes * 60)
        return 1 - Double(model.remainingWorkSeconds) / Double(total)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<18: return "Good afternoon"
        default: return "Good evening"
        }
    }

    private var statusExplanation: String {
        switch model.mode {
        case .paused: model.pauseReason ?? "Your active-time countdown is paused."
        case .idle: "Time away from your Mac is not counted as work. Two minutes away completes a rest automatically."
        case .deferred: "A camera-aware follow-up is scheduled without interrupting your call."
        default: "Faraway counts only active computer use, then offers a short moment to look into the distance."
        }
    }
}

private struct StatisticsPage: View {
    @ObservedObject var store: StatisticsStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your rest rhythm")
                        .font(.largeTitle.weight(.semibold))
                    Text("Stored only on this Mac.")
                        .foregroundStyle(.secondary)
                }

                ForEach([1, 7, 30], id: \.self) { days in
                    let summary = store.summary(forDays: days)
                    VStack(alignment: .leading, spacing: 12) {
                        Text(periodTitle(days))
                            .font(.headline)
                        HStack(spacing: 12) {
                            MetricCard(value: "\(summary.completedBreaks)", label: "completed", systemImage: "checkmark.circle.fill")
                            MetricCard(value: "\(summary.skippedBreaks)", label: "skipped", systemImage: "forward.fill", tint: .orange)
                            MetricCard(value: TimeText.compactDuration(summary.restSeconds), label: "rest time", systemImage: "leaf.fill", tint: .teal)
                            MetricCard(value: "\(summary.meetingReminders)", label: "meeting reminders", systemImage: "video.fill", tint: .blue)
                        }
                    }
                }
            }
            .padding(30)
        }
        .navigationTitle("Statistics")
    }

    private func periodTitle(_ days: Int) -> String {
        switch days {
        case 1: "Today"
        case 7: "Last 7 days"
        default: "Last 30 days"
        }
    }
}

private struct PrivacyPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Private by design")
                        .font(.largeTitle.weight(.semibold))
                    Text("Faraway uses small, local system signals—not your content.")
                        .foregroundStyle(.secondary)
                }

                SurfaceCard {
                    VStack(alignment: .leading, spacing: 18) {
                        PrivacyRow(icon: "video.fill", title: "Camera state only", detail: "Reads whether a camera device is currently in use. It never opens the camera or receives frames.")
                        Divider()
                        PrivacyRow(icon: "cursorarrow.motionlines", title: "Aggregate activity only", detail: "Reads the time since the last input event. It never stores keys, pointer coordinates, or typed text.")
                        Divider()
                        PrivacyRow(icon: "internaldrive.fill", title: "Local storage", detail: "Settings and break summaries stay in this app's local preferences. There is no account, cloud sync, or analytics server.")
                        Divider()
                        PrivacyRow(icon: "rectangle.on.rectangle.slash", title: "No screen capture", detail: "Faraway does not take screenshots, record audio, inspect meetings, or read window contents.")
                    }
                }

                HStack {
                    StatusPill(text: "Camera: \(model.cameraStatus.displayName)", systemImage: model.cameraStatus.systemImage, tint: model.cameraStatus.tint)
                    StatusPill(text: "Notifications: \(model.notificationService.authorizationText)", systemImage: "bell.fill", tint: .blue)
                }
            }
            .padding(30)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .navigationTitle("Privacy")
    }
}

private struct PrivacyRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.mint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
