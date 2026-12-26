import Foundation
import Combine

/// When KeepAwake should switch itself on and off.
struct SchedulePlan: Codable, Equatable {
    var enabled = false
    var turnsOn = false
    var turnsOff = true
    var onMinute = 9 * 60        // minutes after midnight
    var offMinute = 23 * 60
    var days: Set<Int> = [1, 2, 3, 4, 5, 6, 7]   // Calendar weekdays, 1 = Sunday

    /// The latest scheduled switch in (from, to]: true = on, false = off, nil = nothing due.
    ///
    /// A day is the day the session starts. With both times set and "off" not later than "on",
    /// the switch-off belongs to the next morning.
    func action(after from: Date, through to: Date, calendar: Calendar = .current) -> Bool? {
        guard enabled, to > from else { return nil }
        var latest: (date: Date, on: Bool)?
        for back in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: calendar.startOfDay(for: to)),
                  days.contains(calendar.component(.weekday, from: day)) else { continue }
            var events: [(Int, Int, Bool)] = []   // (day shift, minute, on)
            if turnsOn { events.append((0, onMinute, true)) }
            if turnsOff { events.append((turnsOn && offMinute <= onMinute ? 1 : 0, offMinute, false)) }
            for (shift, minute, on) in events {
                guard let target = calendar.date(byAdding: .day, value: shift, to: day),
                      let date = calendar.date(bySettingHour: minute / 60, minute: minute % 60,
                                               second: 0, of: target),
                      date > from, date <= to else { continue }
                if latest == nil || date > latest!.date { latest = (date, on) }
            }
        }
        return latest?.on
    }
}

/// Watches the clock and applies the plan. Only switches at the scheduled moment,
/// so a manual change afterwards is respected until the next one.
@MainActor
final class Scheduler: ObservableObject {
    @Published var plan: SchedulePlan {
        didSet {
            guard plan != oldValue else { return }
            UserDefaults.standard.set(try? JSONEncoder().encode(plan), forKey: "schedule")
            lastCheck = Date()   // editing the plan never switches anything retroactively
        }
    }

    private var lastCheck = Date()
    private var timer: Timer?
    private let apply: @MainActor (Bool) -> Void

    init(apply: @escaping @MainActor (Bool) -> Void) {
        self.apply = apply
        plan = UserDefaults.standard.data(forKey: "schedule")
            .flatMap { try? JSONDecoder().decode(SchedulePlan.self, from: $0) } ?? SchedulePlan()
        let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func check() {
        let now = Date()
        // A switch missed while the Mac was asleep is applied on wake.
        let due = plan.action(after: lastCheck, through: now)
        lastCheck = now
        if let due { apply(due) }
    }
}
