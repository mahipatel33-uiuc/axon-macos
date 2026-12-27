import Foundation

enum TaskGroup: String, CaseIterable {
  case today = "Today"
  case upcoming = "Upcoming"
  case overdue = "Overdue"
  case unscheduled = "Unscheduled"
  case completed = "Completed"
}
enum TaskFilter: String, CaseIterable {
  case all = "All Tasks"
  case today = "Today"
  case upcoming = "Upcoming"
  case completed = "Completed"
  case projects = "Projects"
}
enum TaskOrder: String, CaseIterable {
  case manual = "Manual"
  case priority = "Priority"
  case date = "Planned date"
  case difficulty = "Difficulty"
  case duration = "Duration"
  case created = "Created"
}
extension WorkTask {
  static let categories = [
    "Academic", "Work", "Research", "Startup", "Health", "Personal", "Creative", "Other",
  ]
  static let difficulties = ["Easy", "Moderate", "Challenging"]
  static func icon(_ name: String) -> String {
    let icons = [
      "graduationcap", "briefcase", "magnifyingglass", "paperplane", "heart", "person",
      "paintpalette", "square.grid.2x2",
    ]
    return categories.firstIndex(of: name).map { icons[$0] } ?? "tag"
  }
  static func endOfWeek(_ now: Date) -> Date {
    let c = Calendar.current
    return c.date(byAdding: .day, value: -1, to: c.dateInterval(of: .weekOfYear, for: now)!.end)!
  }
  func group(_ now: Date) -> TaskGroup {
    if done { return .completed }
    let start = Calendar.current.startOfDay(for: now)
    let dates = [planned, deadline].compactMap { $0 }
    guard let day = dates.min() else { return .unscheduled }
    if day < start { return .overdue }
    return Calendar.current.isDate(day, inSameDayAs: now) ? .today : .upcoming
  }
  func copyForReview() -> WorkTask {
    var t = self
    t.id = UUID()
    t.title += " (copy)"
    t.done = false
    t.steps = steps.map { TaskStep(title: $0.title) }
    t.saved = nil
    t.paused = nil
    t.activeSeconds = nil
    t.created = nil; t.blocks=nil
    return t
  }
  static func parse(_ input: String, now: Date) -> WorkTask {
    var t = WorkTask()
    var text = input.trim
    func take(_ pattern: String) -> String? {
      guard let r = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else {
        return nil
      }
      let value = String(text[r]).lowercased()
      text.replaceSubrange(r, with: " ")
      return value
    }
    if let day = take(#"\b(today|tomorrow|this week)\b"#) {
      t.planned =
        day == "this week"
        ? endOfWeek(now)
        : Calendar.current.date(byAdding: .day, value: day == "today" ? 0 : 1, to: now)
    }
    if let value = take(#"\b(high|low|normal)\s+priority\b"#) {
      t.priority = value.hasPrefix("high") ? 1 : value.hasPrefix("low") ? -1 : 0
    }
    if let value = take(#"\b\d{1,4}\s*(minutes?|mins?|m|hours?|hrs?|h)\b"#),
      let n = Int(value.prefix(while: { $0.isNumber }))
    {
      let minutes = n * (value.contains("h") ? 60 : 1)
      if (1...1440).contains(minutes) { t.estimate = minutes } else { text += " " + value }
    }
    t.title = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      .trimmingCharacters(in: CharacterSet(charactersIn: " ,.;"))
    return t
  }
}
extension Memory {
  func recorded(_ t: WorkTask) -> Double {
    t.activeSeconds ?? sessions.filter { $0.task == t.id }.reduce(0) { $0 + $1.elapsed }
  }
  func worked(_ t: WorkTask, at now: Date) -> Double {
    recorded(t) + (active?.task == t.id ? active?.worked(now) ?? 0 : t.paused?.elapsed ?? 0)
  }
  func dueThisWeek(_ now: Date) -> Int {
    let week = Calendar.current.dateInterval(of: .weekOfYear, for: now)!
    return tasks.filter {
      !$0.done && ($0.deadline.map { $0 >= week.start && $0 < week.end } ?? false)
    }.count
  }
  func visibleTasks(
    _ filter: TaskFilter, query: String, order: TaskOrder, project: UUID?, now: Date
  ) -> [WorkTask] {
    let result = tasks.filter { t in
      let name = projects.first { $0.id == t.project }?.name ?? ""
      let fields = [t.title, t.category, t.details ?? "", name] + t.steps.map(\.title)
      guard
        query.trim.isEmpty
          || fields.joined(separator: " ").localizedCaseInsensitiveContains(query.trim)
      else { return false }
      switch filter {
      case .all: return true
      case .today:
        return !t.done
          && [t.planned, t.deadline].compactMap { $0 }.contains {
            Calendar.current.isDate($0, inSameDayAs: now)
          }
      case .upcoming: return t.group(now) == .upcoming
      case .completed: return t.done
      case .projects: return t.project != nil && (project == nil || project == t.project)
      }
    }
    if order == .manual { return result }
    return result.sorted { a, b in
      switch order {
      case .manual: return false
      case .priority: return (a.priority ?? 0) > (b.priority ?? 0)
      case .date: return (a.planned ?? .distantFuture) < (b.planned ?? .distantFuture)
      case .difficulty:
        return (WorkTask.difficulties.firstIndex(of: a.difficulty) ?? 3)
          < (WorkTask.difficulties.firstIndex(of: b.difficulty) ?? 3)
      case .duration: return (a.estimate ?? .max) < (b.estimate ?? .max)
      case .created: return (a.created ?? .distantPast) > (b.created ?? .distantPast)
      }
    }
  }
  func ranked(at now: Date, minutes: Int) -> [(task: WorkTask, reason: String)] {
    CognitiveEngine.rank(CognitiveContext(self,now:now),at:now,window:minutes).map { ($0.task,$0.reason) }
  }
  mutating func setDone(_ id: UUID, _ done: Bool, at date: Date) {
    guard let i = tasks.firstIndex(where: { $0.id == id }), tasks[i].done != done else { return }
    if done {
      if selected == id {
        finish(date, completed: true)
        selected = nil
      }
      if let paused = tasks[i].paused {
        tasks[i].activeSeconds = recorded(tasks[i]) + paused.elapsed
        tasks[i].paused = nil
      }
      if preferences.personalize && preferences.retention > 0 && graph.allows(tasks[i].project) {
        graph.events.append(Observation(date: date, subject: id, event: "completed"))
      }
    } else if let index = graph.events.lastIndex(where: {
      $0.subject == id && $0.event == "completed"
    }) {
      graph.events.remove(at: index)
    }
    tasks[i].done = done
  }
}
extension Array where Element: Identifiable, Element.ID == UUID {
  mutating func moveTaskItem(_ source: UUID, onto target: UUID) -> Bool {
    guard source != target, let i = firstIndex(where: { $0.id == source }),
      let j = firstIndex(where: { $0.id == target })
    else { return false }
    let item = remove(at: i)
    insert(item, at: j)
    return true
  }
}

extension Memory {
  // Keep only the deleted task and its dependencies, never roll back the entire store.
  mutating func removeForUndo(_ id: UUID, at date: Date) -> ((inout Memory) -> Void)? {
    guard let index = tasks.firstIndex(where: { $0.id == id }) else { return nil }
    let events = graph.events.filter { $0.subject == id }
    let moments = graph.moments.filter { $0.task == id }
    let links = graph.edges.filter { $0.from == id || $0.to == id }
    let wasSelected = selected == id
    let history = sessions.filter { $0.task == id }
    let linked = routines.filter { $0.trigger == id || $0.target == id }
    var saved = tasks[index]
    if var running = active, running.task == id {
      running.pause(date)
      saved.paused = running
    }
    let dependentIDs=Set(tasks.filter{$0.dependencies?.contains(id)==true}.map(\.id))
    deleteTask(id)
    reconcile()
    return { d in
      guard !d.tasks.contains(where: { $0.id == id }) else { return }
      d.tasks.insert(saved, at: min(index, d.tasks.count))
      for i in d.tasks.indices where dependentIDs.contains(d.tasks[i].id){ d.tasks[i].dependencies?.insert(id) }
      d.sessions += history
      d.routines += linked
      if wasSelected && d.selected == nil && d.active == nil { d.select(id, at: Date()) }
      d.graph.events += events
      d.graph.moments += moments
      d.reconcile()
      for edge in links where d.graph.authorized([edge.from, edge.to]) { d.graph.link(edge) }
    }
  }
}
