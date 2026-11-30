import Foundation

enum AppMode: String, Codable, Equatable {
    case activeWork
    case cameraCheck
    case meetingNotification
    case deferred
    case breakScreen
    case completed
    case skipped
    case idle
    case paused

    var displayName: String {
        switch self {
        case .activeWork: "Focus time"
        case .cameraCheck: "Checking camera"
        case .meetingNotification: "Gentle reminder"
        case .deferred: "Break deferred"
        case .breakScreen: "Break in progress"
        case .completed: "Break complete"
        case .skipped: "Break skipped"
        case .idle: "Away from Mac"
        case .paused: "Paused"
        }
    }
}

enum CameraStatus: String, Codable, Equatable {
    case active
    case inactive
    case unknown

    var displayName: String {
        switch self {
        case .active: "In use"
        case .inactive: "Not in use"
        case .unknown: "Unavailable"
        }
    }
}

enum CameraBehavior: String, Codable, CaseIterable, Identifiable {
    case bannerOnly
    case recheckFiveMinutes
    case waitUntilOff
    case countAsBreak
    case alwaysShowBreak

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bannerOnly: "Show a compact reminder only"
        case .recheckFiveMinutes: "Remind me, then check in 5 minutes"
        case .waitUntilOff: "Wait until the camera turns off"
        case .countAsBreak: "Count the reminder as a break"
        case .alwaysShowBreak: "Always show the full-screen break"
        }
    }

    var detail: String {
        switch self {
        case .bannerOnly: "Shows one unobtrusive reminder and starts a fresh work interval."
        case .recheckFiveMinutes: "Recommended. Keeps meetings uninterrupted and checks again soon."
        case .waitUntilOff: "Starts the break shortly after the camera is no longer in use."
        case .countAsBreak: "Treats the compact reminder as a completed break."
        case .alwaysShowBreak: "Ignores camera status and opens the overlay every time."
        }
    }
}

enum SkipMode: String, Codable, CaseIterable, Identifiable {
    case gentle
    case balanced
    case strict

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gentle: "Gentle"
        case .balanced: "Balanced"
        case .strict: "Strict"
        }
    }

    func delay(for breakDuration: Int) -> Int {
        switch self {
        case .gentle: 0
        case .balanced: min(5, max(0, breakDuration - 1))
        case .strict: max(1, breakDuration / 2)
        }
    }
}

enum AppTheme: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct WorkSchedule: Codable, Equatable {
    var isEnabled = false
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    var startMinute = 9 * 60
    var endMinute = 18 * 60

    func isActive(at date: Date, calendar: Calendar = .current) -> Bool {
        guard isEnabled else { return true }
        let weekday = calendar.component(.weekday, from: date)
        guard weekdays.contains(weekday) else { return false }
        let minute = calendar.component(.hour, from: date) * 60
            + calendar.component(.minute, from: date)

        if startMinute <= endMinute {
            return minute >= startMinute && minute < endMinute
        }
        return minute >= startMinute || minute < endMinute
    }
}

struct AppSettings: Codable, Equatable {
    var breakIntervalMinutes = 20
    var breakDurationSeconds = 30
    var idleThresholdMinutes = 2
    var cameraBehavior = CameraBehavior.recheckFiveMinutes
    var skipMode = SkipMode.balanced
    var soundEnabled = true
    var animationEnabled = true
    var launchAtStartup = true
    var workSchedule = WorkSchedule()
    var theme = AppTheme.system
    var hasCompletedOnboarding = false

    mutating func normalize() {
        breakIntervalMinutes = min(180, max(5, breakIntervalMinutes))
        breakDurationSeconds = min(300, max(10, breakDurationSeconds))
        idleThresholdMinutes = min(30, max(1, idleThresholdMinutes))
        workSchedule.startMinute = min(1439, max(0, workSchedule.startMinute))
        workSchedule.endMinute = min(1439, max(0, workSchedule.endMinute))
    }
}

enum BreakStatus: String, Codable {
    case completed
    case skipped
    case deferred
    case automaticallyCompletedByIdle
    case failed
}

enum BreakTrigger: String, Codable {
    case scheduled
    case manual
    case cameraBecameInactive
    case idle
}

struct BreakSession: Identifiable, Codable {
    var id = UUID()
    var scheduledAt: Date
    var startedAt: Date?
    var completedAt: Date?
    var durationSeconds: Int
    var status: BreakStatus
    var cameraWasActive: Bool
    var skipReason: String?
    var triggerType: BreakTrigger
}

struct StatisticsSummary {
    var completedBreaks = 0
    var skippedBreaks = 0
    var restSeconds = 0
    var meetingReminders = 0
    var activeDays = 0
}

enum BreakTimingPolicy {
    static let deferredCheckSeconds = 5 * 60
    static let cameraFailureRetrySeconds = 60
    static let minimumMeetingBannerGap: TimeInterval = 10 * 60
    static let activityGraceSeconds: TimeInterval = 30
}

enum CameraPollingPolicy {
    static func interval(for mode: AppMode) -> TimeInterval {
        mode == .breakScreen ? 3 : 10
    }

    static func shouldPoll(lastPoll: Date, now: Date, mode: AppMode) -> Bool {
        guard mode != .cameraCheck else { return false }
        return now.timeIntervalSince(lastPoll) >= interval(for: mode)
    }
}
