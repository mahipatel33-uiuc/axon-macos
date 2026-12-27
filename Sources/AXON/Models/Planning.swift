import Foundation

struct Scenario: Equatable {
  var days = 1, pause = 0, multiplier = 1, deferID: UUID?, offset = 0
  var exclude = Set<UUID>()
  var delayed = 0, extra = 0
  var notBefore = [UUID: Date]()
}
struct PlanSlot: Equatable, Identifiable {
  let task: UUID, time: DateInterval
  var id: Date { time.start }
}
struct Schedule: Equatable {
  var slots = [PlanSlot](), free = [DateInterval](), warnings = [String]()
  var left = 0, buffer = 0
  var capacity: Int { free.reduce(0) { $0 + Int($1.duration / 60) } }
  var longest: Int { Int((free.map(\.duration).max() ?? 0) / 60) }
  func blocks(_ id: UUID) -> [DateInterval] { slots.filter { $0.task == id }.map(\.time) }
}
extension CognitiveContext {
  func clock(_ date: Date, _ minute: Int) -> Date {
    let day = calendar.startOfDay(for: date)
    if minute >= 1440 { return calendar.date(byAdding: .day, value: 1, to: day)! }
    return calendar.date(
      bySettingHour: max(0, minute) / 60, minute: max(0, minute) % 60, second: 0, of: day,
      matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward) ?? day
  }
  func commitments(_ day: Date, late: Int = 0) -> [BusyTime] {
    var items = busy
    if let end = currentEnd, end > now {
      items.append(.init(label: "Current focus", interval: .init(start: now, end: end)))
    }
    func add(_ name: String, _ start: Date, _ end: Date) {
      if start < end { items.append(.init(label: name, interval: .init(start: start, end: end))) }
    }
    if policy.protectedHours {
      add(
        "Protected time", clock(day, policy.protectStart * 60), clock(day, policy.protectEnd * 60))
    }
    for f in facts where f.kind == .weekly {
      for date in [calendar.date(byAdding: .day, value: -1, to: day)!, day]
      where calendar.component(.weekday, from: date) == f.weekday {
        let start = clock(date, f.start)
        add(f.text, start, start.addingTimeInterval(Double(f.duration) * 60))
      }
    }
    items = items.filter { $0.interval.end.addingTimeInterval(Double(policy.recovery) * 60) > now }
      .sorted { $0.interval.start < $1.interval.start }
    if late > 0,
      let i = items.firstIndex(where: {
        $0.label != "Current focus" && $0.label != "Protected time"
      })
    {
      let b = items[i]
      items[i] = BusyTime(
        label: b.label,
        interval: DateInterval(
          start: b.interval.start, end: b.interval.end.addingTimeInterval(Double(late) * 60)))
    }
    return items.filter {
      $0.interval.start < clock(day, 1440) && $0.interval.end > calendar.startOfDay(for: day)
    }
  }
  func openings(_ day: Date, from: Date, late: Int = 0, additional: [DateInterval] = [])
    -> [DateInterval]
  {
    guard policy.weekdays.contains(calendar.component(.weekday, from: day)) else { return [] }
    var cursor = max(from, clock(day, policy.start * 60))
    let end = clock(day, policy.end * 60)
    let gap = Double(max(0, policy.recovery)) * 60
    var result = [DateInterval]()
    let all = commitments(day, late: late).map(\.interval) + additional
    for event in all.sorted(by: { $0.start < $1.start })
    where event.end.addingTimeInterval(gap) > cursor {
      let before = min(end, event.start.addingTimeInterval(-gap))
      if before > cursor { result.append(.init(start: cursor, end: before)) }
      cursor = max(cursor, event.end.addingTimeInterval(gap))
      if cursor >= end { return result }
    }
    if end > cursor { result.append(.init(start: cursor, end: end)) }
    return result
  }
  func immediate(_ limit: Int) -> [Recommendation] {
    guard let slot = openings(now, from: now).first, slot.start == now else { return [] }
    let reserved = tasks.flatMap { t in (t.blocks ?? []).map { (t.id, $0) } }.filter {
      $0.1.end > now
    }.sorted { $0.1.start < $1.1.start }
    var length = min(limit, Int(slot.duration / 60))
    if let next = reserved.first, next.1.start > now {
      length = min(length, Int(next.1.start.timeIntervalSince(now) / 60) - policy.recovery)
    }
    if let next = reserved.first, next.1.start <= now {
      return CognitiveEngine.rank(
        self, at: now, window: min(length, Int(next.1.end.timeIntervalSince(now) / 60))
      ).filter { $0.id == next.0 }
    }
    return CognitiveEngine.rank(self, at: now, window: length).filter { t in
      guard let p = t.task.planned else { return true }
      return calendar.startOfDay(for: p) <= now
    }
  }
  func plan(_ s: Scenario) -> Schedule {
    var result = Schedule()
    let start = calendar.date(byAdding: .day, value: s.offset, to: calendar.startOfDay(for: now))!
    let boundary = calendar.date(byAdding: .day, value: s.days, to: start)!
    let earliest = Date(timeIntervalSince1970: ceil(now.timeIntervalSince1970 / 60) * 60)
      .addingTimeInterval(Double(s.pause + s.extra) * 60)
    var left = [UUID: Int]()
    var done = completed
    var fixed = [DateInterval]()
    for t in tasks {
      let blocks = t.blocks ?? []
      if selected == t.id && currentEnd != nil {
        fixed += blocks.filter { $0.end > now }
        left[t.id] = 0
        result.warnings.append(t.title + " · already in focus, replan after stopping")
        continue
      }
      let inside = blocks.filter { $0.end > now && $0.start < boundary && $0.end > start }
      if s.exclude.contains(t.id) || policy.hidden.contains(t.id)
        || blocks.contains(where: { $0.end > now && ($0.start < start || $0.end > boundary) })
      {
        fixed += inside
        left[t.id] = 0
        continue
      }
      if let p = t.planned, p >= boundary {
        if let due = t.deadline, due < boundary {
          result.warnings.append(t.title + " · deadline before planned day")
        }
        left[t.id] = 0
        continue
      }
      left[t.id] = remaining(t).minutes * s.multiplier
      if remaining(t).source.contains("trial") {
        result.warnings.append(t.title + " · unknown total, trial only")
      }
      if let d = t.deadline, d < calendar.startOfDay(for: now) {
        result.warnings.append(t.title + " · past deadline")
      }
    }
    for i in 0..<s.days {
      let day = calendar.date(byAdding: .day, value: i, to: start)!
      let busy = commitments(day, late: s.delayed)
      var last = Date.distantPast
      for b in busy {
        if b.interval.start < last {
          result.warnings.append("Overlapping commitments · " + b.label)
        }
        last = max(last, b.interval.end)
      }
      let gaps = openings(day, from: earliest, late: s.delayed, additional: fixed)
      if i == 0 && s.extra > 0 {
        let before = earliest.addingTimeInterval(-Double(s.extra) * 60)
        if !openings(day, from: before, late: s.delayed, additional: fixed).contains(where: {
          $0.start == before && $0.end >= earliest
        }) {
          result.warnings.append(
            "Extra activity does not fit at the requested time. Adjust the start or duration.")
        }
      }
      result.free += gaps
      for gap in gaps {
        var cursor = gap.start
        while cursor < gap.end && !Task.isCancelled {
          let available = Int(gap.end.timeIntervalSince(cursor) / 60)
          let ranked = CognitiveEngine.rank(
            self, at: cursor, window: available, done: done, remaining: left)
          let options = ranked.sorted { a, b in
            let sameA = a.task.blocks?.contains { $0.start == cursor } == true
            let sameB = b.task.blocks?.contains { $0.start == cursor } == true
            return sameA && !sameB
          }
          guard
            let choice = options.first(where: { p in
              if let requested = s.notBefore[p.id], requested > cursor { return false }
              if p.id == s.deferID && calendar.isDate(cursor, inSameDayAs: now) { return false }
              if let date = p.task.planned, calendar.startOfDay(for: date) > cursor { return false }
              return true
            })
          else {
            if let next = s.notBefore.values.filter({ $0 > cursor && $0 < gap.end }).min() {
              result.buffer += Int(next.timeIntervalSince(cursor) / 60)
              cursor = next
              continue
            }
            result.buffer += available
            break
          }
          let finish = cursor.addingTimeInterval(Double(choice.minutes) * 60)
          result.slots.append(.init(task: choice.id, time: .init(start: cursor, end: finish)))
          left[choice.id, default: 0] -= choice.minutes
          if left[choice.id] == 0 && !remaining(choice.task).source.contains("trial") {
            done.insert(choice.id)
          }
          cursor = finish.addingTimeInterval(Double(max(0, policy.recovery)) * 60)
        }
      }
    }
    for t in tasks {
      let n = left[t.id] ?? 0
      if n > 0 {
        result.left += n
        let reason = (t.dependencies ?? []).isSubset(of: done) ? "unplaced" : "blocked"
        result.warnings.append("\(t.title) · \(n) min \(reason)")
      }
      if let due = t.deadline, due < boundary,
        n > 0 || (result.blocks(t.id).last?.end ?? .distantPast) > clock(due, 1440)
      {
        result.warnings.append(t.title + " · deadline at risk")
      }
    }
    return result
  }
}

extension CognitiveContext {
  var adjustment: String? {
    let day = calendar.startOfDay(for: now)
    let end = clock(day, 1440)
    for t in tasks {
      let blocks = t.blocks ?? []
      if blocks.contains(where: { b in
        busy.contains { $0.interval.start < b.end && $0.interval.end > b.start }
      }) {
        return "A planned block overlaps a commitment. Compare a revised plan."
      }
      if let d = t.deadline, d < day {
        return "An unfinished task is past its deadline. Review available time."
      }
      if let last = blocks.last, last.end < now {
        return "A planned block ended with work still open. Recalculate remaining work."
      }
      if let date = t.planned, date < day { return "Earlier work is still open. Review the day." }
      if let estimate = t.estimate, (totals[t.id] ?? 0) >= Double(estimate) * 60 {
        return "An estimate has been reached. Update it before planning another session."
      }
    }
    let due = tasks.filter {
      ($0.deadline ?? .distantFuture) < end || ($0.planned ?? .distantFuture) < end
    }
    let needed = due.reduce(0) { $0 + remaining($1).minutes }
    let free = openings(day, from: now).reduce(0) { $0 + Int($1.duration / 60) }
    if needed > free {
      return
        "Today’s task budget exceeds known openings by at least \(needed-free) min. Review estimates and breaks."
    }
    if load == 3 || energy == 1 { return "Try shorter sessions for today’s check-in." }
    return nil
  }
}
