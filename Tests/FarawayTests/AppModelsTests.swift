import XCTest
@testable import Faraway

final class AppModelsTests: XCTestCase {
    func testSettingsNormalizationKeepsMVPBounds() {
        var settings = AppSettings()
        settings.breakIntervalMinutes = 1
        settings.breakDurationSeconds = 900
        settings.idleThresholdMinutes = 0

        settings.normalize()

        XCTAssertEqual(settings.breakIntervalMinutes, 5)
        XCTAssertEqual(settings.breakDurationSeconds, 300)
        XCTAssertEqual(settings.idleThresholdMinutes, 1)
    }

    func testBalancedSkipAppearsAfterFiveSeconds() {
        XCTAssertEqual(SkipMode.gentle.delay(for: 30), 0)
        XCTAssertEqual(SkipMode.balanced.delay(for: 30), 5)
        XCTAssertEqual(SkipMode.strict.delay(for: 30), 15)
    }

    func testWorkScheduleHonorsWeekdayAndHours() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let schedule = WorkSchedule(
            isEnabled: true,
            weekdays: [2, 3, 4, 5, 6],
            startMinute: 9 * 60,
            endMinute: 18 * 60
        )

        let mondayMorning = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 7, day: 20, hour: 10)))
        let mondayEvening = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 7, day: 20, hour: 19)))
        let sundayMorning = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 7, day: 19, hour: 10)))

        XCTAssertTrue(schedule.isActive(at: mondayMorning, calendar: calendar))
        XCTAssertFalse(schedule.isActive(at: mondayEvening, calendar: calendar))
        XCTAssertFalse(schedule.isActive(at: sundayMorning, calendar: calendar))
    }

    func testOvernightScheduleWrapsAcrossMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let schedule = WorkSchedule(
            isEnabled: true,
            weekdays: [2],
            startMinute: 22 * 60,
            endMinute: 6 * 60
        )
        let mondayLate = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 7, day: 20, hour: 23)))
        XCTAssertTrue(schedule.isActive(at: mondayLate, calendar: calendar))
    }

    func testCountdownFormatting() {
        XCTAssertEqual(TimeText.countdown(0), "00:00")
        XCTAssertEqual(TimeText.countdown(768), "12:48")
    }

    func testBreakNotificationUsesEnglishCopyAndDuration() {
        XCTAssertEqual(BreakNotificationCopy.title, "Time for an eye break")
        XCTAssertEqual(
            BreakNotificationCopy.body(durationSeconds: 30),
            "A 30-second break is starting now. Look into the distance and relax your shoulders."
        )
    }

    func testIdleDetectionUsesAnyInputEventType() {
        XCTAssertEqual(SystemActivitySignal.anyInputEventType.rawValue, UInt32.max)
    }

    func testCameraPollingContinuesWhileIdle() {
        let now = Date()
        XCTAssertTrue(CameraPollingPolicy.shouldPoll(
            lastPoll: now.addingTimeInterval(-11),
            now: now,
            mode: .idle
        ))
        XCTAssertFalse(CameraPollingPolicy.shouldPoll(
            lastPoll: now.addingTimeInterval(-9),
            now: now,
            mode: .idle
        ))
        XCTAssertTrue(CameraPollingPolicy.shouldPoll(
            lastPoll: now.addingTimeInterval(-4),
            now: now,
            mode: .breakScreen
        ))
        XCTAssertFalse(CameraPollingPolicy.shouldPoll(
            lastPoll: .distantPast,
            now: now,
            mode: .cameraCheck
        ))
    }

    func testInvalidIdleStatisticsAreMigratedAway() async throws {
        let suiteName = "FarawayTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let now = Date()
        let invalid = BreakSession(
            scheduledAt: now,
            startedAt: now.addingTimeInterval(-18_000),
            completedAt: now,
            durationSeconds: 18_000,
            status: .automaticallyCompletedByIdle,
            cameraWasActive: false,
            skipReason: nil,
            triggerType: .idle
        )
        let valid = BreakSession(
            scheduledAt: now,
            startedAt: now.addingTimeInterval(-120),
            completedAt: now,
            durationSeconds: 120,
            status: .automaticallyCompletedByIdle,
            cameraWasActive: false,
            skipReason: nil,
            triggerType: .idle
        )
        defaults.set(try JSONEncoder().encode([invalid, valid]), forKey: "Faraway.sessions.v1")

        let sessions = await MainActor.run {
            let isolatedDefaults = UserDefaults(suiteName: suiteName)!
            return StatisticsStore(defaults: isolatedDefaults).sessions
        }

        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.durationSeconds, 120)
    }
}
