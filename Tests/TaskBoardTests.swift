import Foundation
import Testing

@testable import AXON

@Test func taskStorageAndEditing() throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let store = LocalStore(folder)
  let now = Date()
  var d = Memory()
  d.saveTask(WorkTask(title: "Title only"), at: now)
  try store.save(d)
  var saved = try store.load()
  #expect(saved.current?.title == "Title only")
  let p = Project(name: "Studio")
  saved.projects = [p]
  var t = WorkTask(
    title: "Research", category: "Custom", estimate: 30, project: p.id, planned: now, priority: 1,
    difficulty: "Easy")
  t.details = "Observe"
  t.deadline = now
  t.steps = [TaskStep(title: "One"), TaskStep(title: "Two")]
  t.steps[1].done = true
  let a = t.steps[0].id
  let b = t.steps[1].id
  let moved = t.steps.moveTaskItem(a, onto: b)
  #expect(moved)
  saved.saveTask(t, at: now)
  t.title = "Edited"
  saved.saveTask(t, at: now)
  try store.save(saved)
  d = try store.load()
  let edited = try #require(d.tasks.last)
  #expect(
    edited.title == "Edited" && edited.details == "Observe" && edited.steps.first?.done == true)
  #expect(
    edited.created != nil && edited.deadline != nil && edited.project == p.id && d.tasks.count == 2)
  #expect(edited.copyForReview().steps.first?.done == false)
  d.setDone(t.id, true, at: now)
  #expect(d.tasks.last?.done == true)
  d.setDone(t.id, false, at: now)
  #expect(d.tasks.last?.done == false)
  d.deleteTask(t.id)
  #expect(d.tasks.count == 1)
}

@Test func taskScheduleAndRanking() {
  let now = Date()
  let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
  var d = Memory()
  var t = WorkTask.parse("Finish biology homework tomorrow, high priority, 45 minutes.", now: now)
  #expect(t.title == "Finish biology homework" && t.estimate == 45 && t.priority == 1)
  #expect(t.group(now) == .upcoming && Calendar.current.isDate(t.planned!, inSameDayAs: tomorrow))
  #expect(WorkTask.parse("  ", now: now).title.isEmpty)
  #expect(WorkTask.parse("Read 0 min", now: now).estimate == nil)
  #expect(d.visibleTasks(.all, query: "", order: .manual, project: nil, now: now).isEmpty)
  t.deadline = now
  d.saveTask(t, at: now)
  let second = WorkTask(title: "Other", estimate: 10, priority: -1)
  d.saveTask(second, at: now.addingTimeInterval(1))
  #expect(d.dueThisWeek(now) == 1)
  #expect(
    d.visibleTasks(.today, query: "BIOLOGY", order: .priority, project: nil, now: now).first?.id
      == t.id)
  #expect(
    d.visibleTasks(.all, query: "", order: .duration, project: nil, now: now).first?.id == second.id
  )
  #expect(
    d.visibleTasks(.all, query: "", order: .created, project: nil, now: now).first?.id == second.id)
  #expect(d.ranked(at: now, minutes: 45).first?.task.id == t.id)
  t.deadline = nil
  t.planned = now
  d.saveTask(t, at: now)
  #expect(t.group(tomorrow) == .overdue)
  t.planned = nil
  #expect(t.group(now) == .unscheduled)
  t.project = UUID()
  d.graph.privateProjects.insert(t.project!)
  d.saveTask(t, at: now)
  #expect(!d.ranked(at: now, minutes: 5).contains { $0.task.id == t.id })
}

@Test func taskTimeWithoutHistory() {
  let now = Date()
  var d = Memory()
  let first = WorkTask(title: "A")
  let second = WorkTask(title: "B")
  d.saveTask(first, at: now)
  d.saveTask(second, at: now)
  d.active = FocusSession(task: first.id, category: "", length: 600, start: now)
  d.select(second.id, at: now.addingTimeInterval(10))
  #expect(d.worked(d.tasks[0], at: now.addingTimeInterval(100)) == 10)
  d.select(first.id, at: now.addingTimeInterval(120))
  d.active?.start = now.addingTimeInterval(150)
  d.finish(now.addingTimeInterval(180), completed: false)
  #expect(d.recorded(d.tasks[0]) == 40 && d.sessions.isEmpty)
  d.active = FocusSession(task: first.id, category: "", length: 5, start: now)
  d.setDone(first.id, true, at: now.addingTimeInterval(60))
  #expect(d.recorded(d.tasks[0]) == 45 && d.active == nil)
}

@Test func taskVoiceRouting() {
  let plan = CommandPlan()
  #expect(plan.steps("Hey AXON, add a task.") == [.task("")])
  #expect(plan.steps("What do I need to do today?") == [.context("plan")])
  #expect(plan.steps("Start focusing on my next task.") == [.context("nextTask")])
  #expect(plan.steps("Move this task to tomorrow.") == [.context("moveTask")])
  #expect(plan.steps("Break this task into smaller steps.") == [.context("taskSteps")])
  #expect(!HandsFree.automatic("Move this task to tomorrow."))
}

@MainActor @Test func taskSuggestionsFromInstalledModel() async throws {
  guard ProcessInfo.processInfo.environment["AXON_TASK_AI"] == "1" else { return }
  defer { LocalAnswers.shared.stop() }
  let draft = WorkTask(title: "Prepare a biology study guide")
  let steps = try await TaskBreakdown.generate(draft.title)
  #expect(steps.count >= 2 && steps.count <= 5)
  #expect(draft.steps.isEmpty)
}

@Test func legacyTaskMigration() throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let store = LocalStore(folder)
  var d = Memory()
  let old = WorkTask(title: "Original", category: "Preserved", difficulty: "Legacy text")
  d.tasks = [old]
  d.sessions = [
    FocusSession(task: old.id, category: old.category, length: 90, elapsed: 37, ended: Date())
  ]
  try store.save(d)
  let migrated = try store.load()
  #expect(migrated.tasks.first?.activeSeconds == 37)
  #expect(migrated.tasks.first?.difficulty == "Legacy text")
  try store.save(migrated)
  let reloaded = try store.load()
  #expect(reloaded.recorded(reloaded.tasks[0]) == 37)
}

@Test func undoTaskDeletion() throws {
  var d = Memory()
  let t = WorkTask(title: "Keep me")
  let now = Date()
  d.saveTask(t, at: now)
  d.routines = [WorkspaceRoutine(name: "Related", target: t.id)]
  d.active = FocusSession(task: t.id, category: "", length: 500, start: now)
  let undo = d.removeForUndo(t.id, at: now.addingTimeInterval(8))
  #expect(d.tasks.isEmpty && d.active == nil && d.routines.isEmpty)
  d.notes = [QuickNote(text: "Later")]
  undo?(&d)
  undo?(&d)
  #expect(d.tasks.count == 1 && d.current?.id == t.id && d.notes.count == 1)
  #expect(d.routines.count == 1 && d.active?.start == nil && d.active?.elapsed == 8)
}
