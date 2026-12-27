import Foundation
import Testing

@testable import AXON

@Test func parser() {
  let p = CommandParser()
  #expect(p.parse("Open Safari") == .open("Safari"))
  #expect(p.parse("Start a 25-minute focus session") == .focus(25))
  #expect(p.parse("Change my focus duration to 30 minutes") == .duration(30))
  #expect(p.parse("Start my coding workspace") == .workspace("coding"))
  #expect(p.parse("I’m overwhelmed") == .simple)
  #expect(p.parse("Remind me to read") == .remind("read"))
  #expect(p.parse("open") == .clarify("Which application should I open?"))
  #expect(p.parse("send mail") == .unsupported)
  #expect(p.parse("focus 0") != .focus(0))
  #expect(p.parse("open /bin/bash") == .open("/bin/bash"))
  #expect(Access.resolve("/bin/bash") == nil)
  #expect(Access.resolve("MissingAXONAppTest123") == nil)
}
@Test func continuity() throws {
  let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = LocalStore(dir)
  var d = try store.load()
  #expect(d.current == nil && d.tasks.isEmpty)
  let now = Date()
  var item = WorkTask(title: "Read")
  d.saveTask(item, at: now)
  item.title = "Review"
  item.saved = SavedWorkspace(
    last: "Opened", next: "Annotate", resources: [.init(path: "/tmp/example.txt")])
  d.saveTask(item, at: now)
  #expect(d.tasks.count == 1 && d.current?.title == "Review")
  d.active = FocusSession(task: item.id, category: "", length: 300, start: now)
  try store.save(d)
  var copy = try LocalStore(dir).load()
  #expect(copy.active?.worked(now.addingTimeInterval(50)) == 50)
  let other = WorkTask(title: "Other")
  copy.saveTask(other, at: now)
  copy.select(other.id, at: now.addingTimeInterval(90))
  #expect(copy.active == nil)
  copy.select(item.id, at: now.addingTimeInterval(200))
  #expect(copy.current?.saved?.resources.first?.path == "/tmp/example.txt")
  #expect(copy.current?.saved?.next == "Annotate")
  #expect(copy.active?.worked(now.addingTimeInterval(200)) == 90)
  copy.active?.start = now.addingTimeInterval(200)
  #expect(copy.active?.worked(now.addingTimeInterval(260)) == 150)
  #expect(copy.active?.worked(now.addingTimeInterval(800)) == 300)
  copy.deleteTask(item.id)
  #expect(copy.active == nil && copy.current == nil)
  try store.erase()
  let erased = try store.load()
  #expect(erased.tasks.isEmpty && erased.active == nil)
}
@Test func recommendations() {
  var d = Memory()
  d.preferences.personalize = true
  d.saveTask(.init(title: "Test", category: "Research"), at: Date())
  #expect(BehavioralPreference.typical(d) == nil)
  for n in [120, 10, 20, 40, 30, 50] {
    d.sessions.append(
      FocusSession(
        category: "research", length: 7200, elapsed: Double(n) * 60, ended: Date(), completed: true)
    )
    if d.sessions.count == 2 { #expect(BehavioralPreference.typical(d) == nil) }
    if d.sessions.count == 3 { #expect(BehavioralPreference.typical(d)?.minutes == 20) }
    if d.sessions.count == 4 { #expect(BehavioralPreference.typical(d)?.minutes == 30) }
  }
  d.sessions.append(
    FocusSession(category: "research", length: 7200, elapsed: 6000, completed: false))
  #expect(BehavioralPreference.typical(d)?.minutes == 30)
  d.preferences.personalize = false
  #expect(BehavioralPreference.typical(d) == nil)
  d.preferences.retention = 0
  d.prune(Date())
  #expect(d.sessions.isEmpty)
}
@Test func workflowAndPermissions() throws {
  var w = Workflow()
  let id = UUID()
  let date = Date()
  let first = w.begin(id, now: date)
  let token = try #require(first)
  #expect(w.begin(id, now: date) == nil)
  w.cancel()
  #expect(!w.valid(token))
  #expect(w.begin(id, now: date) == nil)
  #expect(w.begin(id, now: date.addingTimeInterval(3)) != nil)
  var prefs = UserPreferences()
  let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".txt")
  let ref = ApplicationReference(path: url.path)
  try Data().write(to: url)
  #expect(Access.denial(ref, prefs) != nil)
  prefs.allowFiles = true
  #expect(Access.denial(ref, prefs) == nil)
  prefs.allowFiles = false
  #expect(Access.denial(ref, prefs) != nil)
  try FileManager.default.removeItem(at: url)
  prefs.allowFiles = true
  #expect(Access.denial(ref, prefs) != nil)
}
@Test func plannedTasksAndPrivacy() {
  var d = Memory()
  let day = Date()
  #expect(CommandParser().parse("Show my tasks for today") == .today)
  d.saveTask(.init(title: "Today", planned: day), at: day)
  d.saveTask(.init(title: "Later", planned: day.addingTimeInterval(172800)), at: day)
  d.saveTask(.init(title: "Done", planned: day, done: true), at: day)
  #expect(d.plannedTasks(on: day).map(\.title) == ["Today"])
  d.preferences.retention = 0
  d.active = FocusSession(category: "test", length: 180, start: day)
  d.finish(day.addingTimeInterval(180), completed: true)
  #expect(d.sessions.isEmpty)
}
@Test func corruptSnapshot() throws {
  let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = LocalStore(dir)
  try store.save(Memory())
  try Data("invalid".utf8).write(to: store.url)
  #expect(throws: DecodingError.self) { try store.load() }
}
