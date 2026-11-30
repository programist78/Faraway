import AppKit
import Foundation

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var mode = AppMode.activeWork
    @Published private(set) var cameraStatus = CameraStatus.unknown
    @Published private(set) var remainingWorkSeconds: Int
    @Published private(set) var deferredRemainingSeconds = 0
    @Published private(set) var breakRemainingSeconds = 0
    @Published private(set) var breakTotalSeconds = 0
    @Published private(set) var now = Date()
    @Published private(set) var pausedUntil: Date?
    @Published private(set) var pauseReason: String?
    @Published var showsSkipReasons = false

    let settingsStore: SettingsStore
    let statisticsStore: StatisticsStore
    let activityService: ActivityService
    let launchAtLoginService: LaunchAtLoginService
    let notificationService: NotificationService

    private let cameraService: CameraStatusService
    private let overlayManager = BreakOverlayManager()
    private let bannerManager = MeetingBannerManager()

    private var timerTask: Task<Void, Never>?
    private var meetingTransitionTask: Task<Void, Never>?
    private var isCameraCheckRunning = false
    private var idleBreakCounted = false
    private var modeBeforePause = AppMode.activeWork
    private var modeBeforeIdle = AppMode.activeWork
    private var lastCameraPollAt = Date.distantPast
    private var lastMeetingBannerAt = Date.distantPast
    private var currentBreakStartedAt: Date?
    private var currentBreakTrigger = BreakTrigger.scheduled

    init(
        settingsStore: SettingsStore,
        statisticsStore: StatisticsStore,
        activityService: ActivityService? = nil,
        cameraService: CameraStatusService = CameraStatusService(),
        launchAtLoginService: LaunchAtLoginService? = nil,
        notificationService: NotificationService? = nil
    ) {
        self.settingsStore = settingsStore
        self.statisticsStore = statisticsStore
        self.activityService = activityService ?? ActivityService()
        self.cameraService = cameraService
        self.launchAtLoginService = launchAtLoginService ?? LaunchAtLoginService()
        self.notificationService = notificationService ?? NotificationService()
        remainingWorkSeconds = settingsStore.settings.breakIntervalMinutes * 60
    }

    deinit {
        timerTask?.cancel()
        meetingTransitionTask?.cancel()
    }

    func start() {
        guard timerTask == nil else { return }
        lastCameraPollAt = Date()
        Task { [weak self] in await self?.refreshCameraStatus() }
        if settingsStore.settings.hasCompletedOnboarding {
            notificationService.ensureAuthorization()
            launchAtLoginService.sync(enabled: settingsStore.settings.launchAtStartup)
        } else {
            notificationService.refreshAuthorization()
        }

        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                await self?.tick()
            }
        }
    }

    func finishOnboarding(
        intervalMinutes: Int,
        durationSeconds: Int,
        cameraBehavior: CameraBehavior,
        launchAtStartup: Bool
    ) {
        settingsStore.update {
            $0.breakIntervalMinutes = intervalMinutes
            $0.breakDurationSeconds = durationSeconds
            $0.cameraBehavior = cameraBehavior
            $0.launchAtStartup = launchAtStartup
            $0.hasCompletedOnboarding = true
        }
        notificationService.requestAuthorization()
        launchAtLoginService.sync(enabled: launchAtStartup)
        beginNewCycle()
    }

    func applyTiming(intervalMinutes: Int, durationSeconds: Int, idleMinutes: Int, applyNow: Bool) {
        settingsStore.update {
            $0.breakIntervalMinutes = intervalMinutes
            $0.breakDurationSeconds = durationSeconds
            $0.idleThresholdMinutes = idleMinutes
        }
        if applyNow && mode != .breakScreen && mode != .completed {
            beginNewCycle()
        }
    }

    func setLaunchAtStartup(_ enabled: Bool) {
        settingsStore.update { $0.launchAtStartup = enabled }
        launchAtLoginService.sync(enabled: enabled)
    }

    func takeBreakNow() {
        meetingTransitionTask?.cancel()
        bannerManager.hide()
        startBreak(trigger: .manual)
    }

    func resetTimer() {
        beginNewCycle()
    }

    func pause(for seconds: TimeInterval) {
        pausedUntil = Date().addingTimeInterval(seconds)
        enterPaused(reason: "Paused until \(pausedUntil!.formatted(date: .omitted, time: .shortened))")
    }

    func pauseUntilTomorrow() {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date().addingTimeInterval(86_400)
        pausedUntil = tomorrow
        enterPaused(reason: "Paused until tomorrow")
    }

    func resume() {
        pausedUntil = nil
        pauseReason = nil
        if mode == .paused {
            mode = modeBeforePause == .paused ? .activeWork : modeBeforePause
        }
    }

    func requestSkipReasons() {
        guard skipIsAvailable, mode == .breakScreen else { return }
        showsSkipReasons = true
    }

    func cancelSkip() {
        showsSkipReasons = false
    }

    func skipBreak(reason: String) {
        guard mode == .breakScreen else { return }
        showsSkipReasons = false
        let elapsed = max(0, breakTotalSeconds - breakRemainingSeconds)
        statisticsStore.record(BreakSession(
            scheduledAt: currentBreakStartedAt ?? Date(),
            startedAt: currentBreakStartedAt,
            completedAt: Date(),
            durationSeconds: elapsed,
            status: .skipped,
            cameraWasActive: cameraStatus == .active,
            skipReason: reason,
            triggerType: currentBreakTrigger
        ))
        mode = .skipped
        overlayManager.hide(restoreFocus: true)
        breakRemainingSeconds = 0
        deferredRemainingSeconds = BreakTimingPolicy.deferredCheckSeconds
        mode = .deferred
    }

    var skipIsAvailable: Bool {
        guard breakTotalSeconds > 0 else { return false }
        let elapsed = breakTotalSeconds - breakRemainingSeconds
        return elapsed >= settingsStore.settings.skipMode.delay(for: breakTotalSeconds)
    }

    var breakProgress: Double {
        guard breakTotalSeconds > 0 else { return 0 }
        return min(1, max(0, Double(breakTotalSeconds - breakRemainingSeconds) / Double(breakTotalSeconds)))
    }

    var nextCountdownSeconds: Int {
        switch mode {
        case .deferred: deferredRemainingSeconds
        case .breakScreen, .completed: breakRemainingSeconds
        default: remainingWorkSeconds
        }
    }

    var isManuallyPaused: Bool {
        guard let pausedUntil else { return false }
        return pausedUntil > Date()
    }

    var menuBarSymbol: String {
        switch mode {
        case .breakScreen, .completed: "eye.fill"
        case .paused, .idle: "pause.circle.fill"
        case .cameraCheck, .meetingNotification: "video.fill"
        default: "eye"
        }
    }

    private func tick() async {
        now = Date()

        if CameraPollingPolicy.shouldPoll(lastPoll: lastCameraPollAt, now: now, mode: mode) {
            lastCameraPollAt = now
            Task { [weak self] in await self?.refreshCameraStatus() }
        }

        if mode == .breakScreen {
            breakRemainingSeconds = max(0, breakRemainingSeconds - 1)
            if breakRemainingSeconds == 0 {
                completeBreak()
            }
            return
        }

        if mode == .completed || mode == .meetingNotification || mode == .cameraCheck {
            return
        }

        guard settingsStore.settings.hasCompletedOnboarding else {
            enterPaused(reason: "Finish setup to start the timer")
            return
        }

        if let pausedUntil, pausedUntil <= now {
            self.pausedUntil = nil
            pauseReason = nil
        }

        if let pausedUntil, pausedUntil > now {
            enterPaused(reason: "Paused until \(pausedUntil.formatted(date: .omitted, time: .shortened))")
            return
        }
        if activityService.isPausedBySystem {
            enterPaused(reason: activityService.isSleeping ? "Paused while your Mac sleeps" : "Paused while your Mac is locked")
            return
        }
        if !settingsStore.settings.workSchedule.isActive(at: now) {
            enterPaused(reason: "Outside your active schedule")
            return
        }
        leavePausedIfNeeded()

        let idleSeconds = activityService.idleSeconds
        let idleThreshold = TimeInterval(settingsStore.settings.idleThresholdMinutes * 60)
        if idleSeconds >= idleThreshold {
            if !idleBreakCounted {
                idleBreakCounted = true
                statisticsStore.record(BreakSession(
                    scheduledAt: now,
                    startedAt: now.addingTimeInterval(-idleThreshold),
                    completedAt: now,
                    durationSeconds: Int(idleThreshold),
                    status: .automaticallyCompletedByIdle,
                    cameraWasActive: false,
                    skipReason: nil,
                    triggerType: .idle
                ))
                remainingWorkSeconds = settingsStore.settings.breakIntervalMinutes * 60
                deferredRemainingSeconds = 0
            }
            if mode != .idle {
                modeBeforeIdle = .activeWork
                mode = .idle
            }
            return
        }

        if idleSeconds >= BreakTimingPolicy.activityGraceSeconds {
            if mode != .idle {
                modeBeforeIdle = mode == .deferred ? .deferred : .activeWork
                mode = .idle
            }
            return
        }

        if idleSeconds < 5 {
            if mode == .idle {
                mode = idleBreakCounted ? .activeWork : modeBeforeIdle
            }
            idleBreakCounted = false
        }

        switch mode {
        case .activeWork:
            remainingWorkSeconds = max(0, remainingWorkSeconds - 1)
            if remainingWorkSeconds == 0 {
                await performCameraCheck()
            }
        case .deferred:
            deferredRemainingSeconds = max(0, deferredRemainingSeconds - 1)
            if deferredRemainingSeconds == 0 {
                await performCameraCheck()
            }
        case .idle:
            break
        default:
            mode = .activeWork
        }
    }

    private func performCameraCheck() async {
        guard !isCameraCheckRunning else { return }
        isCameraCheckRunning = true
        mode = .cameraCheck
        let status = await cameraService.currentStatus()
        cameraStatus = status
        isCameraCheckRunning = false

        switch status {
        case .active:
            handleActiveCamera()
        case .inactive:
            startBreak(trigger: settingsStore.settings.cameraBehavior == .waitUntilOff ? .cameraBecameInactive : .scheduled)
        case .unknown:
            notificationService.sendCameraUnavailableNotice()
            statisticsStore.record(BreakSession(
                scheduledAt: Date(),
                startedAt: nil,
                completedAt: Date(),
                durationSeconds: 0,
                status: .failed,
                cameraWasActive: false,
                skipReason: "Camera status unavailable",
                triggerType: .scheduled
            ))
            deferredRemainingSeconds = BreakTimingPolicy.cameraFailureRetrySeconds
            mode = .deferred
        }
    }

    private func handleActiveCamera() {
        switch settingsStore.settings.cameraBehavior {
        case .alwaysShowBreak:
            startBreak(trigger: .scheduled)
        case .bannerOnly:
            showMeetingBanner { [weak self] in self?.beginNewCycle() }
        case .recheckFiveMinutes:
            showMeetingBanner { [weak self] in self?.deferNextCheck(by: BreakTimingPolicy.deferredCheckSeconds) }
        case .waitUntilOff:
            showMeetingBanner { [weak self] in self?.deferNextCheck(by: 5) }
        case .countAsBreak:
            statisticsStore.record(BreakSession(
                scheduledAt: Date(),
                startedAt: nil,
                completedAt: Date(),
                durationSeconds: 0,
                status: .completed,
                cameraWasActive: true,
                skipReason: nil,
                triggerType: .scheduled
            ))
            showMeetingBanner { [weak self] in self?.beginNewCycle() }
        }
    }

    private func showMeetingBanner(next: @escaping @MainActor () -> Void) {
        let shouldShow = Date().timeIntervalSince(lastMeetingBannerAt) >= BreakTimingPolicy.minimumMeetingBannerGap
        guard shouldShow else {
            next()
            return
        }

        lastMeetingBannerAt = Date()
        mode = .meetingNotification
        statisticsStore.record(BreakSession(
            scheduledAt: Date(),
            startedAt: nil,
            completedAt: Date(),
            durationSeconds: 0,
            status: .deferred,
            cameraWasActive: true,
            skipReason: nil,
            triggerType: .scheduled
        ))
        bannerManager.show(model: self)
        meetingTransitionTask?.cancel()
        meetingTransitionTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled, let self, self.mode == .meetingNotification else { return }
            self.bannerManager.hide()
            next()
        }
    }

    private func startBreak(trigger: BreakTrigger) {
        guard mode != .breakScreen else { return }
        meetingTransitionTask?.cancel()
        bannerManager.hide()
        currentBreakStartedAt = Date()
        currentBreakTrigger = trigger
        breakTotalSeconds = settingsStore.settings.breakDurationSeconds
        breakRemainingSeconds = breakTotalSeconds
        showsSkipReasons = false
        mode = .breakScreen
        notificationService.sendBreakStartingNotice(
            durationSeconds: breakTotalSeconds,
            soundEnabled: settingsStore.settings.soundEnabled
        )
        overlayManager.show(model: self)
    }

    private func completeBreak() {
        guard mode == .breakScreen else { return }
        let finishedAt = Date()
        statisticsStore.record(BreakSession(
            scheduledAt: currentBreakStartedAt ?? finishedAt,
            startedAt: currentBreakStartedAt,
            completedAt: finishedAt,
            durationSeconds: breakTotalSeconds,
            status: .completed,
            cameraWasActive: false,
            skipReason: nil,
            triggerType: currentBreakTrigger
        ))
        mode = .completed
        if settingsStore.settings.soundEnabled {
            notificationService.playBreakCompleteSound()
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard let self, self.mode == .completed else { return }
            self.overlayManager.hide(restoreFocus: true)
            self.beginNewCycle()
        }
    }

    private func deferNextCheck(by seconds: Int) {
        deferredRemainingSeconds = seconds
        mode = .deferred
    }

    private func beginNewCycle() {
        meetingTransitionTask?.cancel()
        bannerManager.hide()
        remainingWorkSeconds = settingsStore.settings.breakIntervalMinutes * 60
        deferredRemainingSeconds = 0
        breakRemainingSeconds = 0
        breakTotalSeconds = 0
        pauseReason = nil
        showsSkipReasons = false
        mode = .activeWork
    }

    private func enterPaused(reason: String) {
        if mode != .paused {
            modeBeforePause = mode == .idle ? modeBeforeIdle : mode
            mode = .paused
        }
        pauseReason = reason
    }

    private func leavePausedIfNeeded() {
        if mode == .paused {
            mode = modeBeforePause == .paused ? .activeWork : modeBeforePause
            pauseReason = nil
        }
    }

    private func refreshCameraStatus() async {
        guard !isCameraCheckRunning else { return }
        isCameraCheckRunning = true
        cameraStatus = await cameraService.currentStatus()
        isCameraCheckRunning = false
    }
}
