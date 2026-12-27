import Foundation
import Testing

@testable import AXON

@Test func CognitiveConstraints() {
  var d = Memory()
  let now = Date()
  var t = WorkTask(title: "Lab", estimate: 90, priority: 1)
  let first = WorkTask(title: "Read", estimate: 10)
  t.dependencies = [first.id]
  t.deadline = now
  d.tasks = [t, first]
  func picks() -> [Recommendation] { CognitiveEngine.rank(.init(d, now: now), at: now, window: 20) }
  #expect(picks().map(\.id) == [first.id])
  d.tasks[1].done = true
  #expect(picks().isEmpty)
  d.tasks[0].divisible = true
  #expect(picks().first?.reason.contains("due today") == true)
  #expect(picks().first?.minutes == 20)
  d.graph.ignored.insert(t.id)
  #expect(picks().isEmpty)
}

@Test func CognitiveSchedule() {
  var d = Memory()
  var c = Calendar(identifier: .gregorian)
  c.timeZone = TimeZone(identifier: "America/Chicago")!
  let day = c.date(from: .init(year: 2026, month: 3, day: 8))!
  d.policy.start = 0
  d.policy.end = 24
  let empty = CognitiveContext(d, now: day, calendar: c)
  #expect(empty.plan(Scenario()).capacity == 23 * 60)
  let start = empty.clock(day, 540)
  d.policy.start = 9
  d.policy.end = 12
  d.policy.recovery = 0
  d.graph.scopes.insert(.calendar)
  for i in [30, 45] {
    d.graph.put(
      Node(
        title: "Meet \(i)", scheduled: start.addingTimeInterval(Double(i) * 60),
        scheduledEnd: start.addingTimeInterval(Double(i + 30) * 60), scope: .calendar))
  }
  var t = WorkTask(title: "Study", estimate: 120)
  t.divisible = true
  t.deadline = day
  d.tasks = [t]
  let ctx = CognitiveContext(d, now: start, calendar: c)
  let plan = ctx.plan(Scenario())
  #expect(plan.capacity == 135 && plan.left == 0)
  #expect(
    plan.slots.allSatisfy { slot in
      !ctx.busy.contains { $0.interval.start < slot.time.end && slot.time.start < $0.interval.end }
    })
  let later = ctx.plan(Scenario(pause: 120))
  #expect(later.left == 60 && !later.warnings.isEmpty)
  #expect(d.tasks[0].planned == nil && d.tasks[0].blocks == nil)
}
@Test func CognitiveMemory() throws {
  let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = LocalStore(dir)
  var d = Memory()
  let f = PersonalFact(text: "Lab", kind: .weekly)
  let denied = d.remember(f)
  #expect(!denied)
  d.policy.memory = true
  let allowed = d.remember(f)
  #expect(allowed)
  try store.save(d)
  let saved = try store.load()
  #expect(saved.personal?.count == 1)
  #expect(CognitiveContext(saved, now: Date(), temporary: true).facts.isEmpty)
  d.policy.memory = false
  #expect(CognitiveContext(d, now: Date()).facts.isEmpty)
  d.personal = nil
  try store.save(d)
  let cleared = try store.load()
  #expect(cleared.personal == nil)
  #expect(Behavior.median([3, 1, 2, 100]) == 2.5)
}
@Test func CognitiveApproval() {
  let now = Date()
  var d = Memory()
  d.tasks = [WorkTask(title: "First", estimate: 5), WorkTask(title: "Second", estimate: 5)]
  var plan = Schedule()
  for (i, t) in d.tasks.enumerated() {
    plan.slots.append(
      .init(task: t.id, time: .init(start: now.addingTimeInterval(Double(i) * 600), duration: 300)))
  }
  #expect(ScheduleEdit(d, plan, approved: false) == nil)
  let edit = ScheduleEdit(d, plan, approved: true)!
  let changed = edit.applying(d)!
  #expect(changed.tasks[0].planned == now)
  #expect(edit.applying(changed, reverse: true)?.tasks[0].planned == nil)
  d.tasks.removeLast()
  #expect(edit.applying(d) == nil && d.tasks[0].planned == nil)
  #expect(
    AgentTool.parse(
      "organize my week, identify my upcoming deadlines, and prepare a study schedule") == .week)
  #expect(AgentTool.parse("execute shell command") == nil)
}

@Test @MainActor func CognitiveJournalGrant() throws {
  let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let j = JournalSession(directory: dir)
  try j.create("temporary fixture passphrase")
  let id = try #require(j.currentID)
  try j.change(id) { $0.body = "study secret" }
  let range = NSRange(location: 0, length: 5)
  #expect(j.excerpt(matching: "") == nil)
  #expect(j.share(id, range: range, confirmed: true))
  #expect(j.excerpt(matching: "study") == "study")
  #expect(j.excerpt(matching: "secret") == nil)
  j.revokeExcerpt()
  #expect(j.excerpt(matching: "") == nil)
  #expect(j.share(id, range: range, confirmed: true))
  j.lock()
  #expect(j.excerpt(matching: "") == nil)
  #expect(!j.share(id, range: range, confirmed: true))
}
@Test func CognitiveGraph() {
  var d = Memory()
  let a = WorkTask(title: "Literature")
  let b = WorkTask(title: "Research", dependencies: [a.id])
  d.tasks = [a, b]
  d.graph.scopes.insert(.tasks)
  d.reconcile()
  #expect(d.libraryGraph.edges.first?.type == .depends)
  d.graph.scopes.remove(.tasks)
  d.reconcile()
  #expect(d.libraryGraph.edges.isEmpty && d.graph.nodes.isEmpty)
}

@Test func CognitiveStudentResearchAndPrivacy() {
  var d = Memory()
  var c = Calendar(identifier: .gregorian)
  c.timeZone = TimeZone(identifier: "Europe/London")!
  let now = c.date(from: .init(year: 2026, month: 10, day: 26, hour: 9))!
  let a = Project(name: "Course")
  let b = Project(name: "Lab")
  d.projects = [a, b]
  var t = WorkTask(title: "Biology", estimate: 25, project: a.id, priority: 1)
  t.deadline = now
  let other = WorkTask(
    title: "Research", estimate: 90, project: b.id, difficulty: "Challenging", dependencies: [t.id])
  d.tasks = [other, t]
  d.policy.memory = true
  let remembered = d.remember(
    PersonalFact(text: "Seminar", kind: .weekly, weekday: 2, start: 540, duration: 60))
  #expect(remembered)
  let ctx = CognitiveContext(d, now: now, calendar: c)
  #expect(ctx.immediate(50).isEmpty)
  let plan = ctx.plan(Scenario())
  #expect(plan.slots.first?.task == t.id && plan.slots.last?.task == other.id)
  #expect(plan.slots.first!.time.start >= now.addingTimeInterval(3900))
  #expect(plan.slots.first!.time.end <= plan.slots.last!.time.start)
  d.graph.privateProjects.insert(a.id)
  let restricted = CognitiveContext(d, now: now, calendar: c)
  #expect(restricted.tasks.count == 1 && restricted.plan(Scenario()).slots.isEmpty)
  #expect(d.depends(other.id, on: t.id))
}
@Test func CognitiveLearningAndFeedback() {
  var d = Memory()
  let now = Date()
  var t = WorkTask(title: "Project", category: "Work", estimate: 20, done: true)
  t.activeSeconds = 1620
  d.tasks = [t, WorkTask(title: "Next")]
  d.preferences.personalize = true
  d.policy.feedback = true
  d.feedback(t.id, accepted: true)
  d.feedback(t.id, accepted: false)
  let stats = Behavior(d)
  #expect(stats.errors == [7] && stats.rate("recommend") == "1 of 2")
  d.policy.feedback = false
  d.reconcile()
  #expect(Behavior(d).values("recommend").isEmpty)
  d.policy.useHistory = false
  #expect(Behavior(d).tasks.isEmpty && CognitiveContext(d, now: now).history.isEmpty)
}
@Test func CognitiveAutumnAndQuietHours() {
  var c = Calendar(identifier: .gregorian)
  c.timeZone = TimeZone(identifier: "America/Chicago")!
  let day = c.date(from: .init(year: 2026, month: 11, day: 1))!
  var d = Memory()
  d.policy.start = 0
  d.policy.end = 24
  d.policy.recovery = 0
  #expect(CognitiveContext(d, now: day, calendar: c).plan(Scenario()).capacity == 1500)
  d.policy.protectedHours = true
  #expect(CognitiveContext(d, now: day, calendar: c).plan(Scenario()).capacity == 1440)
  d.policy.weekdays = []
  #expect(CognitiveContext(d, now: day, calendar: c).plan(Scenario()).capacity == 0)
}
@Test func CognitiveCancel() async {
  let task = Task.detached { () -> Schedule in
    while !Task.isCancelled { await Task.yield() }
    var d = Memory()
    d.tasks = [WorkTask(title: "No write", estimate: 5)]
    return CognitiveContext(d, now: Date()).plan(Scenario(days: 7))
  }
  task.cancel()
  let cancelled = await task.value
  #expect(cancelled.slots.isEmpty)
}
@Test func CognitiveRankingAndOverload() {
  var d = Memory()
  let now = Date()
  var t = WorkTask(title: "Large", estimate: 100, priority: 1, divisible: true)
  t.deadline = now.addingTimeInterval(-90000)
  d.tasks = [t, WorkTask(title: "Read", estimate: 10, priority: -1)]
  d.policy.weights = [0, 100, 0, 0, 0, 0, 0]
  d.policy.reported = now
  d.policy.energy = 1
  let ctx = CognitiveContext(d, now: now)
  let first = CognitiveEngine.rank(ctx, at: now, window: 90).first!
  #expect(first.id == t.id && first.score == 1 && first.minutes == 15)
  #expect(ctx.plan(Scenario()).warnings.contains { $0.contains("past deadline") })
  #expect(ctx.plan(Scenario(pause: 1440)).left == 110)
  #expect(ctx.adjustment != nil)
}

@Test func CognitiveStartBoundsAndPauses() {
  let c = Calendar.current
  let date = c.startOfDay(for: Date()).addingTimeInterval(12 * 3600)
  var d = Memory()
  let t = WorkTask(title: "Analyze results", estimate: 30)
  d.tasks = [t]
  let requested = date.addingTimeInterval(3600)
  let result = CognitiveContext(d, now: date).plan(Scenario(notBefore: [t.id: requested]))
  #expect(result.slots.first?.time.start == requested)
  d.preferences.personalize = true
  let a = FocusSession(
    task: t.id, category: "", length: 1800, elapsed: 600, began: date,
    ended: date.addingTimeInterval(900))
  var b = FocusSession(
    task: t.id, category: "", length: 1800, elapsed: 60, began: date.addingTimeInterval(1200),
    ended: date.addingTimeInterval(3000))
  d.sessions = [a, b]
  #expect(Behavior(d).gaps == [5])
  b.began = nil
  d.sessions = [a, b]
  #expect(Behavior(d).gaps.isEmpty)
}

@Test func calendarRefreshRequiresConsent() {
  var graph = KnowledgeGraphStore()
  let item = Node(title:"Seminar",source:"test",scope:.calendar)
  graph.scopes.insert(.calendar)
  #expect(!graph.replaceCalendar([item]) == true)
  graph.refreshCalendar = true
  #expect(graph.replaceCalendar([item]) == true)
  #expect(!graph.replaceCalendar([item]) == true)
  var revised = item
  revised.title = "Lab"
  revised.id = UUID()
  #expect(graph.replaceCalendar([revised]) == true)
  #expect(graph.nodes[item.id]?.title == "Lab")
  #expect(graph.replaceCalendar([]) == true)
  #expect(graph.nodes.isEmpty)
  graph.scopes.remove(.calendar)
  #expect(!graph.replaceCalendar([item]) == true)
}
