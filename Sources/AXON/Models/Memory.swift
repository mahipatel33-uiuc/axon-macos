import Foundation

struct UserProfile: Codable { var name = NSFullUserName().components(separatedBy: " ").first ?? "" }
struct UserPreferences: Codable {
  var minutes = 25, retention = 30, scale = 1.0
  var floating = true, askOnPause = true, personalize = false
  var allowApps = false, allowFiles = false
  var shortcut = 0
}
struct Project: Codable, Identifiable {
  var id = UUID()
  var name: String
}
struct TaskStep: Codable, Identifiable {
  var id = UUID()
  var title: String
  var done = false
}
struct WorkTask: Codable, Identifiable {
  var id = UUID()
  var title = ""
  var category = ""
  var estimate: Int?
  var project: UUID?
  var steps = [TaskStep]()
  var planned: Date?
  var done = false
  var priority: Int?
  var difficulty = ""
  var saved: SavedWorkspace?
  var paused: FocusSession?
  var details: String?
  var deadline: Date?
  var created: Date?
  var activeSeconds: Double?
  var dependencies: Set<UUID>?
  var divisible: Bool?
  var blocks: [DateInterval]?
}
struct ApplicationReference: Codable, Identifiable, Equatable {
  var path: String
  var id: String { path }
  var url: URL { URL(fileURLWithPath: path) }
  var app: Bool { url.pathExtension.lowercased() == "app" }
}
struct SavedWorkspace: Codable {
  var last = ""
  var next = ""
  var resources = [ApplicationReference]()
  var timestamp = Date()
}
struct WorkspaceRoutine: Codable, Identifiable {
  var id = UUID()
  var name = ""
  var resources = [ApplicationReference]()
  var minutes: Int?
  var trigger: UUID?
  var target: UUID?
  var confirm = true
}
struct QuickNote: Codable, Identifiable {
  var id = UUID()
  var text: String
  var project: UUID?
}
struct Reminder: Codable, Identifiable {
  var id = UUID()
  var title: String
  var due: Date
  var presented: Bool?
}
struct HistoryEntry: Codable, Identifiable {
  var id = UUID()
  var date = Date()
  var text: String
}
typealias CommandHistory = HistoryEntry
typealias ActivityLog = HistoryEntry
struct FocusSession: Codable, Identifiable {
  var id = UUID()
  var task: UUID?
  var category: String
  var length: Double
  var elapsed = 0.0
  var start: Date?
  var began: Date?
  var ended: Date?
  var completed = false
  func worked(_ now: Date) -> Double {
    min(length, elapsed + max(0, now.timeIntervalSince(start ?? now)))
  }
  mutating func pause(_ now: Date) {
    elapsed = worked(now)
    start = nil
  }
}
struct Memory: Codable {
  var cognition: CognitivePreferences?
  var personal: [PersonalFact]?
  var knowledge: KnowledgeGraphStore? = KnowledgeGraphStore()
  var profile = UserProfile()
  var preferences = UserPreferences()
  var tasks = [WorkTask]()
  var categories: [String]?
  var projects = [Project]()
  var notes = [QuickNote]()
  var reminders = [Reminder]()
  var routines = [WorkspaceRoutine]()
  var history = [ActivityLog]()
  var commands = [CommandHistory]()
  var sessions = [FocusSession]()
  var selected: UUID?
  var active: FocusSession?
  var current: WorkTask? { tasks.first { $0.id == selected } }
  func plannedTasks(on date: Date) -> [WorkTask] {
    tasks.filter { t in
      !t.done && t.planned.map { Calendar.current.isDate($0, inSameDayAs: date) } == true
    }
  }
  mutating func saveTask(_ task: WorkTask, at now: Date) {
    if let i = tasks.firstIndex(where: { $0.id == task.id }) {
      var edited = task
      if edited.planned != tasks[i].planned {edited.blocks=nil}
      edited.created = tasks[i].created ?? task.created
      edited.activeSeconds = tasks[i].activeSeconds ?? task.activeSeconds
      tasks[i] = edited
    } else {
      var new = task
      new.created = new.created ?? now
      tasks.append(new)
    }
    if selected == nil && active == nil && !task.done { select(task.id, at: now) }
  }
  mutating func select(_ id: UUID?, at now: Date) {
    guard id != selected else { return }
    if let i = tasks.firstIndex(where: { $0.id == selected }) {
      active?.pause(now)
      tasks[i].paused = active
    } else if active != nil {
      finish(now, completed: false)
    }
    selected = id
    active = nil
    if let i = tasks.firstIndex(where: { $0.id == id }) {
      active = tasks[i].paused
      tasks[i].paused = nil
    }
  }
  mutating func finish(_ now: Date, completed: Bool) {
    guard var f = active else { return }
    f.pause(now)
    f.ended = now
    f.completed = completed
    if let i = tasks.firstIndex(where: { $0.id == f.task }) {
      tasks[i].activeSeconds = recorded(tasks[i]) + f.elapsed
    }
    if preferences.personalize && preferences.retention > 0 && graph.allows(current?.project)
      && f.elapsed > 0
    {
      sessions.append(f)
    }
    active = nil
  }
  mutating func prune(_ now: Date) {
    let cutoff = now.addingTimeInterval(-86400 * Double(preferences.retention))
    if var g = knowledge {
      g.events.removeAll { $0.date <= cutoff }
      g.moments.removeAll { !$0.bookmark && $0.date <= cutoff }
      knowledge = g
    }
    history.removeAll { $0.date <= cutoff }
    commands.removeAll { $0.date <= cutoff }
    sessions.removeAll { ($0.ended ?? .distantPast) <= cutoff }
  }
  mutating func deleteTask(_ id: UUID) {
    if selected == id {
      active = nil
      selected = nil
    }
    tasks.removeAll { $0.id == id }
    for i in tasks.indices { tasks[i].dependencies?.remove(id) }
    sessions.removeAll { $0.task == id }
    routines.removeAll { $0.trigger == id || $0.target == id }
  }
}
struct BehavioralPreference {
  let minutes: Int, count: Int
  static func typical(_ data: Memory) -> Self? {
    guard data.preferences.personalize, data.graph.suggestions,
      let category = data.current?.category, !category.isEmpty
    else { return nil }
    guard data.graph.allows(data.current?.project) else { return nil }
    let allowed = Set(
      data.tasks.filter {
        data.graph.allows($0.project) && (data.graph.cross || $0.project == data.current?.project)
      }.map(\.id))
    let times = data.sessions.filter {
      ($0.task.map { allowed.contains($0) } ?? (data.current?.project == nil)) && $0.completed
        && $0.elapsed >= 60
        && $0.category.caseInsensitiveCompare(category) == .orderedSame
    }.suffix(5).map { $0.elapsed / 60 }.sorted()
    guard times.count >= 3 else { return nil }
    return Self(
      minutes: Int(((times[(times.count - 1) / 2] + times[times.count / 2]) / 2).rounded()),
      count: times.count)
  }
}
