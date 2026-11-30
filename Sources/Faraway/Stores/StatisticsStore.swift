import Foundation

@MainActor
final class StatisticsStore: ObservableObject {
    @Published private(set) var sessions: [BreakSession]

    private let defaults: UserDefaults
    private let storageKey = "Faraway.sessions.v1"
    private let invalidIdleMigrationKey = "Faraway.migration.invalidIdleSessions.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([BreakSession].self, from: data) {
            sessions = decoded
        } else {
            sessions = []
        }

        var needsPersist = false
        if !defaults.bool(forKey: invalidIdleMigrationKey) {
            let previousCount = sessions.count
            sessions.removeAll {
                $0.status == .automaticallyCompletedByIdle && $0.durationSeconds > 30 * 60
            }
            needsPersist = sessions.count != previousCount
            defaults.set(true, forKey: invalidIdleMigrationKey)
        }

        let countBeforePruning = sessions.count
        prune()
        needsPersist = needsPersist || sessions.count != countBeforePruning
        if needsPersist { persist() }
    }

    func record(_ session: BreakSession) {
        sessions.append(session)
        prune()
        persist()
    }

    func summary(forDays days: Int, now: Date = Date(), calendar: Calendar = .current) -> StatisticsSummary {
        let startOfToday = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -(max(1, days) - 1), to: startOfToday) ?? startOfToday
        let filtered = sessions.filter { ($0.completedAt ?? $0.scheduledAt) >= start }
        let completed = filtered.filter { $0.status == .completed || $0.status == .automaticallyCompletedByIdle }
        let daySet = Set(completed.map { calendar.startOfDay(for: $0.completedAt ?? $0.scheduledAt) })

        return StatisticsSummary(
            completedBreaks: completed.count,
            skippedBreaks: filtered.filter { $0.status == .skipped }.count,
            restSeconds: completed.reduce(0) { $0 + $1.durationSeconds },
            meetingReminders: filtered.filter { $0.status == .deferred }.count,
            activeDays: daySet.count
        )
    }

    private func prune(now: Date = Date()) {
        let cutoff = Calendar.current.date(byAdding: .day, value: -90, to: now) ?? now
        sessions.removeAll { ($0.completedAt ?? $0.scheduledAt) < cutoff }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(sessions) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
