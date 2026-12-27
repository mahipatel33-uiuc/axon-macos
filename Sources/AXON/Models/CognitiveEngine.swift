import Foundation

struct PersonalFact: Identifiable, Codable, Equatable {
  enum Kind: String, Codable, CaseIterable {
    case goal = "Goal"
    case course = "Course"
    case project = "Project"
    case instruction = "Instruction"
    case morning = "Difficult work in morning"
    case weekly = "Weekly commitment"
    case pattern = "Confirmed pattern"
    case other = "Other"
  }
  var id = UUID(), text = "", kind = Kind.other, source = "Memory Center"
  var created = Date(), updated = Date()
  var weekday = 2, start = 540, duration = 60
}
struct CognitivePreferences: Codable, Equatable {
  static let labels = [
    "Deadline", "Importance", "Time fit", "Energy", "Goals", "History", "Readiness",
  ]
  static let baseline = [25, 20, 15, 10, 10, 10, 10]
  var weights = baseline
  var start = 8, end = 22, recovery = 5
  var memory = false, useCalendar = true, useHistory = true, feedback = false
  var energy = 2, load = 2
  var reported: Date?
  var protectedHours = false, protectStart = 12, protectEnd = 13
  var weekdays = Set(1...7)
  var hidden = Set<UUID>()
}
extension Memory {
  var policy: CognitivePreferences {
    get { cognition ?? CognitivePreferences() }
    set { cognition = newValue }
  }
  var canLearn: Bool { preferences.personalize && preferences.retention > 0 && policy.useHistory }
  func canPlan(_ t: WorkTask) -> Bool {
    graph.allows(t.project) && !graph.ignored.contains(t.id) && graph.nodes[t.id]?.excluded != true
  }
}
struct BusyTime: Equatable { let label: String, interval: DateInterval }
struct CognitiveContext {
  let now: Date, calendar: Calendar, policy: CognitivePreferences
  let tasks: [WorkTask], history: [Observation], facts: [PersonalFact]
  let completed: Set<UUID>, selected: UUID?, preferred: Int
  let totals: [UUID: Double], durations: [String: [Int]], busy: [BusyTime]
  let energy: Int, load: Int, currentEnd: Date?, goalProjects: Set<UUID>
  init(_ d: Memory, now: Date, calendar c: Calendar = .current, temporary: Bool = false) {
    self.now = now
    calendar = c
    let p = d.policy
    policy = p
    let allowed = d.tasks.filter { d.canPlan($0) }
    let ids = Set(allowed.map(\.id))
    tasks = allowed.filter { !$0.done }
    completed = Set(allowed.filter(\.done).map(\.id))
    selected = d.selected.flatMap { ids.contains($0) ? $0 : nil }
    preferred = min(240, max(1, d.preferences.minutes))
    let current = p.reported.map { c.isDate($0, inSameDayAs: now) } ?? false
    energy = current ? p.energy : 2
    load = current ? p.load : 2
    facts = p.memory && !temporary ? d.personal ?? [] : []
    let learn = d.canLearn && !temporary
    history = learn ? d.graph.events.filter { ids.contains($0.subject) } : []
    var times = [UUID: Double]()
    var samples = [String: [Int]]()
    for t in allowed {
      let worked = d.worked(t, at: now)
      times[t.id] = worked
      if learn && t.done && !t.category.isEmpty && worked >= 60 {
        samples[t.category, default: []].append(Int(ceil(worked / 60)))
      }
    }
    totals = times
    durations = samples
    let permitted = d.graph.nodes.values.filter { d.graph.permits($0) && $0.confirmed }
    goalProjects = Set(permitted.filter { $0.kind == .goal }.compactMap(\.project))
    busy =
      p.useCalendar
      ? permitted.compactMap { n -> BusyTime? in
        guard n.scope == .calendar, let start = n.scheduled else { return nil }
        let end = n.scheduledEnd ?? c.date(byAdding: .day, value: 1, to: c.startOfDay(for: start))!
        guard end > start, end.addingTimeInterval(Double(p.recovery) * 60) > now else { return nil }
        return BusyTime(label: n.title, interval: .init(start: start, end: end))
      }.sorted { $0.interval.start < $1.interval.start } : []
    if let active = d.active, active.start != nil {
      currentEnd = now.addingTimeInterval(max(0, active.length - active.worked(now)))
    } else {
      currentEnd = nil
    }
  }
  func remaining(_ t: WorkTask) -> (minutes: Int, source: String) {
    let used = Int((totals[t.id] ?? 0) / 60)
    if let n = t.estimate, n > used { return (n - used, "estimate less active time") }
    if t.estimate == nil, let a = durations[t.category]?.sorted(), a.count >= 5 {
      let median = (a[(a.count - 1) / 2] + a[a.count / 2]) / 2
      if median > used {
        return (
          median - used,
          "category median · \(a.count) tasks · middle half \(a[a.count/4])–\(a[(3*a.count)/4]) min total"
        )
      }
    }
    return (preferred, "unknown total · trial only")
  }
}
struct Recommendation: Identifiable {
  let task: WorkTask, score: Double, minutes: Int, remaining: Int, reason: String, evidence: String
  var id: UUID { task.id }
  var step: String {
    task.steps.first { !$0.done }?.title ?? task.saved.flatMap {
      $0.next.trim.isEmpty ? nil : $0.next
    } ?? "Open the materials for “\(task.title)” and identify the first action."
  }
}
enum CognitiveEngine {
  static func rank(
    _ ctx: CognitiveContext, at date: Date, window: Int, done: Set<UUID>? = nil,
    remaining: [UUID: Int] = [:]
  ) -> [Recommendation] {
    guard window > 0 else { return [] }
    let c = ctx.calendar
    let p = ctx.policy
    let weights =
      p.weights.count == 7 && p.weights.contains(where: { $0 > 0 })
      ? p.weights : CognitivePreferences.baseline
    let hour = c.component(.hour, from: date)
    return ctx.tasks.compactMap { t -> Recommendation? in
      guard !p.hidden.contains(t.id), (t.dependencies ?? []).isSubset(of: done ?? ctx.completed)
      else { return nil }
      let estimate = ctx.remaining(t)
      let n = remaining[t.id] ?? estimate.minutes
      guard n > 0 else { return nil }
      let divisible =
        t.divisible == true || t.steps.contains(where: { !$0.done })
        || estimate.source.contains("trial")
      guard n <= min(240, window) || divisible else { return nil }
      var why = [String]()
      var urgency = 0.0
      if let due = t.deadline {
        let days =
          c.dateComponents([.day], from: c.startOfDay(for: date), to: c.startOfDay(for: due)).day
          ?? 0
        urgency = 1 / Double(max(0, days) + 1)
        why.append(
          days < 0
            ? "past due"
            : days == 0
              ? "due today"
              : days == 1 ? "due tomorrow" : "due " + due.formatted(.dateTime.month().day()))
      }
      let planned = t.planned.map { c.startOfDay(for: $0) <= date } ?? false
      if planned { why.append("planned by today") }
      if t.priority == 1 { why.append("high priority") }
      let difficulty = WorkTask.difficulties.firstIndex(of: t.difficulty).map { $0 + 1 } ?? 2
      let morning = difficulty == 3 && ctx.facts.contains { $0.kind == .morning }
      let energy = morning ? (hour < 12 ? 1.0 : 0.0) : 1 - Double(abs(ctx.energy - difficulty)) / 2
      if morning { why.append("morning preference") }
      let goal =
        t.project.map { ctx.goalProjects.contains($0) } == true
        || ctx.facts.contains { f in
          f.kind == .goal
            && f.text.split(separator: " ").contains {
              $0.count >= 4 && t.title.localizedCaseInsensitiveContains(String($0))
            }
        }
      if goal { why.append("goal match") }
      let events = ctx.history.filter { $0.subject == t.id }
      let delays = events.filter { $0.event == "postpone" }.count
      let votes = events.filter { $0.event == "recommend" || $0.event == "helpful" }
      var pattern = 0.5
      if votes.count >= 3 && p.feedback {
        pattern = votes.reduce(0) { $0 + $1.value } / Double(votes.count)
      }
      let known = ctx.history.filter { $0.event == "completed" }
      if known.count >= 8 {
        let same = known.filter { c.component(.hour, from: $0.date) / 4 == hour / 4 }.count
        pattern = (pattern + Double(same) / Double(known.count)) / 2
      }
      if delays >= 2 { why.append("deferred \(delays) times") }
      var ready = planned ? 0.45 : 0.0
      if ctx.selected == t.id { ready += 0.25 }
      if t.steps.contains(where: { !$0.done }) { ready += 0.2 }
      if delays >= 2 { ready += 0.1 }
      let values: [Double] = [
        urgency, Double((t.priority ?? 0) + 1) / 2, min(1, Double(window) / Double(n)), energy,
        goal ? 1 : 0, pattern, ready,
      ]
      var sum = 0.0
      var total = 0.0
      for i in values.indices {
        let w = Double(max(0, min(100, weights[i])))
        sum += w * max(0, min(1, values[i]))
        total += w
      }
      let cap = ctx.load == 3 || ctx.energy == 1 ? min(ctx.preferred, 15) : ctx.preferred
      let length = min(n, window, divisible ? cap : 240)
      why.append(length < n ? "\(length) min portion of \(n) min" : "\(length) min fits")
      let evidence = zip(CognitivePreferences.labels, values).map { "\($0.0) \(Int($0.1*100))%" }
        .joined(separator: " · ")
      return Recommendation(
        task: t, score: sum / max(total, 1), minutes: length, remaining: n,
        reason: why.joined(separator: " · "), evidence: estimate.source + " · " + evidence)
    }.sorted { $0.score > $1.score }
  }
}

extension Memory {
  func depends(_ id: UUID, on target: UUID) -> Bool {
    var todo = [id]
    var seen = Set<UUID>()
    while let current = todo.popLast() {
      if current == target { return true }
      if seen.insert(current).inserted, let t = tasks.first(where: { $0.id == current }) {
        todo.append(contentsOf: t.dependencies ?? [])
      }
    }
    return false
  }
}
