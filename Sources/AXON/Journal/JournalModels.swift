import Foundation

struct TrialCheck: Identifiable, Codable, Equatable {
  var id = UUID()
  var date = Date()
  var observation = ""
  var outcome = ""
}
struct PersonalTrial: Codable, Equatable {
  var start = Date()
  var end = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
  var plan = ""
  var before = ""
  var checks = [TrialCheck]()
  var after = ""
}
struct JournalEntry: Identifiable, Codable, Equatable {
  var id = UUID()
  var created = Date()
  var modified = Date()
  var title = ""
  var body = ""
  var reflections: [ReflectionNote]?
  var memoryRange: NSRange?
  var linkedMemory: UUID?
  var tags = ""
  var mood = ""
  var favorite = false
  var bookmark = false
  var readOnly = false
  var experiment: PersonalTrial?
  var label: String {
    title.trim.isEmpty ? (experiment == nil ? "Untitled entry" : "Personal experiment") : title
  }
  var searchable: String {
    var parts = [title, body, tags, mood]
    if let trial = experiment {
      parts += [trial.plan, trial.before, trial.after]
      for check in trial.checks { parts += [check.observation, check.outcome] }
    }
    return parts.joined(separator: " ")
  }
}
struct PageRecord: Identifiable, Codable {
  enum Value: Codable {
    case plain(JournalEntry)
    case protected(JournalEnvelope)
  }
  let id: UUID
  var value: Value
  init(_ entry: JournalEntry) {
    id = entry.id
    value = .plain(entry)
  }
  var plain: JournalEntry? {
    if case .plain(let e) = value { return e }
    return nil
  }
  var scope: String { "AXON.Journal.page.v1." + id.uuidString }
}
struct Notebook: Codable {
  var pages = [PageRecord]()
  var fontSize = 18.0
  var idleMinutes = 5
}
enum JournalShelf: String, CaseIterable {
  case all = "All entries"
  case favorites = "Favorites"
  case bookmarks = "Bookmarks"
  case experiments = "Experiments"
}
enum JournalDialog: Identifiable, Equatable {
  case unlock(UUID)
  case protect(UUID)
  case removeLock(UUID)
  case erase(UUID)
  case deleteBook
  case restore(URL)
  var id: String { String(describing: self) }
}
enum JournalScreen: Equatable {
  case cover, credentials, writing, library, preferences, replay
  case reflection(UUID)
  case insert(UUID)
}
