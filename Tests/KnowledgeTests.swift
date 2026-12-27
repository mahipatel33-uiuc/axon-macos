import CoreGraphics
import CoreText
import Foundation
import Testing

@testable import AXON

@Test func scoringAndBoundaries() {
  var g = KnowledgeGraphStore()
  let a = Node(title: "Café attention research", project: UUID())
  let b = Node(title: "Cafe attention practice", project: UUID())
  let c = Node(title: "Another practice", project: a.project)
  for n in [a, b, c] { g.put(n) }
  #expect(g.weights.score([1, nil, nil, nil, nil]) == 1)
  #expect(g.weights.score([nil, nil, nil, nil, nil]) == 0)
  #expect(g.duplicate(Node(title: a.title, project: a.project))?.id == a.id)
  #expect(ThoughtPatternEngine(g, project: a.project, all: true).suggestion(a.id, b.id) == nil)
  g.cross = true
  let engine = ThoughtPatternEngine(g, project: nil, all: true)
  #expect(engine.suggestion(a.id, c.id) == nil)
  guard let link = engine.suggestion(a.id, b.id) else {
    Issue.record("missing link")
    return
  }
  #expect(link.strength > 0 && link.strength <= 1)
  #expect(engine.themes().contains { $0.0 == "cafe" })
  g.reject(link, forever: false)
  #expect(ThoughtPatternEngine(g, project: nil, all: true).neighbors(a.id).isEmpty)
  g.privateProjects.insert(b.project!)
  #expect(ThoughtPatternEngine(g, project: nil, all: true).records[b.id] == nil)
}
@Test func legacyAndDeletion() throws {
  let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  var d = Memory()
  d.preferences.personalize = true
  d.knowledge = nil
  let store = LocalStore(dir)
  d.notes = [QuickNote(text: "Past note")]
  try store.save(d)
  d = try store.load()
  #expect(!d.preferences.personalize && d.notes.count == 1 && d.graph.nodes.isEmpty)
  d.graph.scopes.insert(.notes)
  d.reconcile()
  let n = Node(title: "Private thought")
  d.graph.put(n)
  let id = d.notes[0].id
  d.graph.link(
    Edge(from: id, to: n.id, type: .related, evidence: "manual", strength: 1, confirmed: true))
  try store.save(d)
  d = try store.load()
  #expect(d.graph.edges.count == 1)
  #expect(ThoughtPatternEngine(d.graph, project: nil).path(id, n.id) == [id, n.id])
  d.notes = []
  d.reconcile()
  #expect(d.graph.nodes[id] == nil && d.graph.edges.isEmpty)
  d.graph.remove([n.id])
  #expect(d.graph.nodes.isEmpty)
}
@Test func ranking() {
  var g = KnowledgeGraphStore()
  #expect(
    LivingMemoryEngine(engine: ThoughtPatternEngine(g, project: nil)).search("", context: nil)
      .isEmpty)
  let n = Node(title: "Early intention", pinned: true)
  g.put(n)
  g.put(Node(title: "Later intention"))
  let results = LivingMemoryEngine(engine: ThoughtPatternEngine(g, project: nil)).search(
    "intention", context: nil)
  #expect(results.first?.0.id == n.id)
}
@Test func recoveryAndFriction() {
  var d = Memory()
  let t = WorkTask(
    title: "Review",
    saved: SavedWorkspace(last: "Draft", next: "Test", resources: [.init(path: "/tmp/demo")]))
  let b = WorkTask(title: "Other")
  d.saveTask(t, at: Date())
  d.saveTask(b, at: Date())
  d.preferences.personalize = true
  #expect(CognitiveFrictionEngine.suggestion(d) == nil)
  for _ in 0..<5 { d.graph.events.append(Observation(subject: b.id, event: "start")) }
  for _ in 0..<2 { d.graph.events.append(Observation(subject: t.id, event: "postpone")) }
  #expect(CognitiveFrictionEngine.suggestion(d) == nil)
  d.graph.events.append(Observation(subject: t.id, event: "postpone"))
  #expect(CognitiveFrictionEngine.suggestion(d) != nil)
  d.active = FocusSession(task: t.id, category: "", length: 300, start: Date())
  #expect(CognitiveFrictionEngine.suggestion(d) == nil)
  d.preferences.allowFiles = true
  let snap = ContextTimelineEngine.snapshot(d)!
  #expect(snap.next == "Test" && snap.resources.count == 1)
  #expect(PredictiveWorkspaceEngine.offer(d)?.resources == snap.resources)
  d.graph.moments = [snap]
  d.active = nil
  d.selected = nil
  #expect(AttentionRecoveryEngine.task(d)?.id == t.id)
  d.deleteTask(t.id)
  d.reconcile()
  #expect(d.graph.moments.isEmpty)
  d.resetLearning()
  #expect(d.graph.events.isEmpty && !d.preferences.personalize)
}
@Test func boundedImports() throws {
  let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let file = dir.appending(path: "note.md")
  try String(repeating: "sample ", count: 5000).write(to: file, atomically: true, encoding: .utf8)
  let node = try ContextBridge.read(file, folder: false)
  #expect(node.text.count == 24000)
  let folder = try ContextBridge.read(dir, folder: true)
  #expect(folder.text == "note.md")
  var d = Memory()
  d.graph.scopes.insert(.files)
  d.graph.put(node)
  d.graph.scopes.remove(.files)
  d.reconcile()
  #expect(d.graph.nodes.isEmpty)
}
@Test func jobsAndEvidence() async throws {
  var d = Memory()
  let a = Node(title: "Allow campus access", text: "Which door?")
  let b = Node(title: "Do not allow campus access", text: "Which door?")
  d.graph.put(a)
  d.graph.put(b)
  d.graph.put(Node(title: "UNSELECTED"))
  var job = Assignment(
    objective: "Compare access decisions", sources: [a.id, b.id], tools: Set(LocalRules.options),
    perspectives: Perspective.requested("Engineer and psychologist"),
    deadline: Date().addingTimeInterval(60), budget: 2000)
  let result = try await LocalRules().analyze(job, graph: d.graph)
  #expect(
    result.contains("Possible conflict") && result.contains("2 mentions")
      && result.contains("Psychologist") && !result.contains("UNSELECTED"))
  d.graph.jobs = [job]
  IncubationJobManager.cancel(job.id, in: &d.graph)
  #expect(!IncubationJobManager.eligible(d.graph.jobs[0], in: d.graph))
  job.provider = "Unavailable"
  await #expect(throws: AnalysisError.unavailable) {
    try await LocalRules().analyze(job, graph: d.graph)
  }
  job.deadline = Date.distantPast
  #expect(!IncubationJobManager.eligible(job, in: d.graph))
  d.graph.remove([b.id])
  #expect(d.graph.jobs.isEmpty)
}
@Test func spatialAndRevocation() throws {
  var d = Memory()
  let project = Project(name: "Local")
  d.projects = [project]
  let a = Node(title: "Planning", project: project.id)
  let b = Node(title: "Review", project: project.id)
  d.graph.put(a)
  d.graph.put(b)
  d.graph.spaces = [Space(name: "Studio", positions: [a.id: CGPoint(x: 7, y: 9)])]
  d.graph.link(
    Edge(from: a.id, to: b.id, type: .related, evidence: "User", strength: 1, confirmed: true))
  let decoded = try JSONDecoder().decode(Memory.self, from: JSONEncoder().encode(d))
  #expect(decoded.graph.spaces.first?.positions[a.id]?.x == 7)
  d.graph.privateProjects.insert(project.id)
  d.reconcile()
  #expect(d.graph.edges.isEmpty && d.graph.visible(project.id).isEmpty)
  #expect(!d.graph.authorized([a.id, b.id]))
}
@Test func graphScale() {
  var g = KnowledgeGraphStore()
  let start = Date()
  for i in 0..<5000 { g.put(Node(title: "Document topic\(i)")) }
  let e = ThoughtPatternEngine(g, project: nil)
  let found = LivingMemoryEngine(engine: e).search("topic4999", context: nil)
  #expect(found.first?.0.title == "Document topic4999")
  #expect(e.records.count == 5000)
  print("5000-node creation, indexing and search seconds", Date().timeIntervalSince(start))
}
@Test func advancedCommands() {
  let p = CommandParser()
  #expect(p.parse("Show my thought map.") == .map("map"))
  #expect(p.parse("I got distracted.") == .context("recover"))
  #expect(
    p.parse("What was I working on last week?") == .context("what was i working on last week"))
  #expect(
    p.parse("Evaluate this idea as an engineer.") == .review("Evaluate this idea as an engineer."))
  #expect(p.parse("Read my mind") == Intent.unsupported)
}
@MainActor @Test func queueCancellationAndDelivery() async throws {
  let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let store = LocalStore(dir)
  let m = Companion(store: store)
  let node = Node(title: "Study", text: "What changed?")
  m.data.graph.put(node)
  var job = Assignment(
    objective: "Find questions", sources: [node.id], tools: ["Questions"], perspectives: [],
    deadline: Date().addingTimeInterval(30), budget: 1000)
  m.data.graph.jobs = [job]
  m.runQueue(powerAvailable: false)
  #expect(m.data.graph.jobs[0].state == .queued)
  let second = Companion(store: store)
  second.runQueue(powerAvailable: true)
  IncubationJobManager.cancel(job.id, in: &second.data.graph)
  try await Task.sleep(for: .milliseconds(50))
  #expect(
    second.data.graph.jobs.first?.state == .cancelled && second.data.graph.jobs.first?.brief == "")
  job.id = UUID()
  second.data.graph.jobs = [job]
  second.runQueue(powerAvailable: true)
  for _ in 0..<100 where second.worker != nil { try await Task.sleep(for: .milliseconds(20)) }
  let copy = try store.load()
  #expect(copy.graph.jobs.first?.state == .complete)
  #expect(copy.graph.jobs.first?.brief.contains("what changed?") == true)
  second.data.graph.remove([node.id])
  #expect(second.data.graph.jobs.isEmpty)
}
@Test func repeatedUseAndScopeChanges() throws {
  var d = Memory()
  let p = Project(name: "Shared")
  let q = Project(name: "Other")
  d.projects = [p, q]
  let a = Node(title: "Blue", project: p.id)
  let b = Node(title: "Green", project: q.id)
  d.graph.put(a)
  d.graph.put(b)
  d.preferences.personalize = true
  d.graph.cross = true
  for _ in 0..<2 {
    let run = UUID()
    for node in [a, b] {
      d.graph.events.append(Observation(subject: node.id, event: "view", session: run))
    }
  }
  let e = ThoughtPatternEngine(d.graph, project: p.id, all: true)
  var link = try #require(e.suggestion(a.id, b.id))
  #expect(link.type == .together)
  link.confirmed = true
  d.graph.link(link)
  d.graph.jobs = [
    Assignment(
      objective: "Review", sources: [a.id, b.id], tools: ["Questions"], perspectives: [],
      deadline: Date().addingTimeInterval(120), budget: 3200)
  ]
  d.graph.cross = false
  d.reconcile()
  #expect(d.graph.jobs.isEmpty && d.graph.edges.isEmpty)
  d.graph.cross = true
  d.graph.reject(link, forever: true)
  #expect(ThoughtPatternEngine(d.graph, project: nil, all: true).suggestion(a.id, b.id) == nil)
  d.preferences.personalize = false
  d.reconcile()
  #expect(d.graph.events.isEmpty)
}
@Test func revisionMergeAndRetention() {
  var d = Memory()
  var a = Node(title: "Original")
  let b = Node(title: "Duplicate", text: "Second source")
  d.graph.put(a)
  d.graph.put(b)
  a.title = "Revision"
  d.graph.put(a)
  #expect(d.graph.nodes[a.id]?.revisions.first?.title == "Original")
  d.graph.merge(a.id, b.id)
  #expect(d.graph.nodes[b.id] == nil && d.graph.nodes[a.id]?.text.contains("Second source") == true)
  let task = WorkTask(title: "Return")
  d.saveTask(task, at: Date())
  let old = Moment(date: .distantPast, task: task.id, title: "Return", last: "Old", next: "New")
  var pinned = old
  pinned.id = UUID()
  pinned.bookmark = true
  d.graph.moments = [old, pinned]
  d.prune(Date())
  #expect(d.graph.moments.map(\.id) == [pinned.id])
}

@Test func pdfAndMissingFile() throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  let url = folder.appending(path: "fixture.pdf")
  var media = CGRect(x: 0, y: 0, width: 480, height: 360)
  let writer = try #require(CGContext(url as CFURL, mediaBox: &media, nil))
  writer.beginPDFPage(nil)
  writer.textPosition = CGPoint(x: 30, y: 210)
  CTLineDraw(
    CTLineCreateWithAttributedString(NSAttributedString(string: "Selected paper sample")), writer)
  writer.endPDFPage()
  writer.closePDF()
  let pdf = try ContextBridge.read(url, folder: false)
  #expect(pdf.text.contains("Selected paper sample"))
  try FileManager.default.removeItem(at: url)
  #expect(throws: BridgeIssue.denied) { try ContextBridge.read(url, folder: false) }
}
@Test func inactiveScopeCannotRun() async throws {
  var d = Memory()
  let n = Node(title: "Source", scope: .links)
  d.graph.put(n)
  let job = Assignment(
    objective: "No access", sources: [n.id], tools: ["Questions"], perspectives: [],
    deadline: Date().addingTimeInterval(20), budget: 800)
  await #expect(throws: AnalysisError.revoked) {
    try await LocalRules().analyze(job, graph: d.graph)
  }
  let now = Date()
  let event = Observation(subject: n.id, event: "view")
  d.graph.events = [event]
  d.preferences.retention = 0
  d.prune(now.addingTimeInterval(1))
  #expect(d.graph.events.isEmpty)
}
