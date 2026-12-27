import Foundation

extension Memory {
  var graph: KnowledgeGraphStore {
    get { knowledge ?? KnowledgeGraphStore() }
    set { knowledge = newValue }
  }
  mutating func reconcile() {
    guard var g = knowledge else { return }
    if !g.scopes.contains(.calendar) { g.refreshCalendar = nil }
    let taskProjects = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0.project) })
    let taskIDs = Set(tasks.map(\.id))
    let noteIDs = Set(notes.map(\.id))
    let projectIDs = Set(projects.map(\.id))
    var live = Set<UUID>()
    func mirror(
      _ id: UUID, _ title: String, _ body: String, _ project: UUID?, _ kind: Kind, _ scope: Scope
    ) {
      guard g.scopes.contains(scope), g.allows(project), !g.ignored.contains(id) else { return }
      live.insert(id)
      if let old = g.nodes[id], old.title == title, old.text == body, old.project == project {
        return
      }
      var node =
        g.nodes[id]
        ?? Node(id: id, title: title, kind: kind, source: "AXON " + scope.rawValue, scope: scope)
      node.title = title
      node.text = body
      node.project = project
      g.put(node)
    }
    if g.scopes.contains(.tasks) {
      for t in tasks {
        mirror(
          t.id, t.title,
          ([t.category,t.details ?? "",t.deadline.map{"Deadline "+$0.formatted(date:.abbreviated,time:.omitted)} ?? "", t.saved?.last ?? "", t.saved?.next ?? ""] + t.steps.map(\.title)).joined(
            separator: " "), t.project, .task, .tasks)
      }
    }
    if g.scopes.contains(.notes) {
      for n in notes { mirror(n.id, String(n.text.prefix(60)), n.text, n.project, .note, .notes) }
    }
    if g.scopes.contains(.projects) {
      for p in projects { mirror(p.id, p.name, "", p.id, .project, .projects) }
    }
    if g.scopes.contains(.intentions) {
      for r in reminders { mirror(r.id, r.title, r.due.formatted(), nil, .reminder, .intentions) }
    }
    if g.scopes.contains(.routines) {
      for r in routines {
        let p = r.target.flatMap { taskProjects[$0] ?? nil }
        if let trigger = r.trigger, let linked = taskProjects[trigger] ?? nil,
          !g.allows(linked) || (!g.cross && p != linked)
        {
          continue
        }
        mirror(r.id, r.name, "", p, .routine, .routines)
      }
    }
    if g.scopes.contains(.sessions) && preferences.personalize {
      for s in sessions {
        mirror(
          s.id, s.category + " session", s.ended?.formatted() ?? "",
          s.task.flatMap { taskProjects[$0] ?? nil }, .session, .sessions)
      }
    }
    let doomed = Set(
      g.nodes.values.filter {
        !g.scopes.contains($0.scope) || ($0.scope.mirrored && !live.contains($0.id))
      }.map(\.id))
    g.remove(doomed)
    let excluded = Set(g.nodes.values.filter { !g.permits($0) }.map(\.id))
    g.invalidate(excluded)
    for id in excluded { g.nodes[id]?.visited = nil }
    if !g.cross {
      let invalid = Set(g.edges.filter { !g.authorized([$0.from, $0.to]) }.map(\.id))
      g.edges.removeAll { invalid.contains($0.id) }
    }
    let stale = Set(g.jobs.filter { !g.authorized($0.sources) }.map(\.id))
    g.jobs.removeAll { stale.contains($0.id) }
    let privateIDs = g.privateProjects
    g.muted = g.muted.intersection(taskIDs)
    let privateTasks = tasks.filter { !g.allows($0.project) }.map(\.id)
    g.muted.subtract(privateTasks)
    g.moments.removeAll {
      !taskIDs.contains($0.task)
        || ($0.project.map { privateIDs.contains($0) || !projectIDs.contains($0) } ?? false)
        || (taskProjects[$0.task] ?? nil) != $0.project
    }
    for i in g.moments.indices { g.moments[i].notes.removeAll { !noteIDs.contains($0) } }
    let subjects = Set(tasks.filter { g.allows($0.project) }.map(\.id)).union(g.nodes.keys)
    g.events.removeAll { !subjects.contains($0.subject) }
    if !policy.feedback {g.events.removeAll{$0.event=="recommend" || $0.event=="helpful"}}
    if !preferences.personalize || preferences.retention == 0 {
      g.events = []
      g.accepted = [:]
    }
    for id in excluded { g.nodes[id]?.embedding = nil }
    if !preferences.allowFiles || !preferences.allowApps {
      let allowApps = preferences.allowApps
      let allowFiles = preferences.allowFiles
      for i in g.moments.indices {
        g.moments[i].resources.removeAll { $0.app ? !allowApps : !allowFiles }
      }
    }
    let permittedKeys = Set(
      (g.moments.map(\.id)
        + routines.filter { g.allows($0.target.flatMap { taskProjects[$0] ?? nil }) }.map(\.id)
        + tasks.filter { g.allows($0.project) }.map(\.id)).map(\.uuidString))
    g.accepted = g.accepted.filter { permittedKeys.contains(String($0.key.prefix(36))) }
    g.avoided = g.avoided.filter { permittedKeys.contains(String($0.prefix(36))) }
    if !g.scopes.contains(.notes) { for i in g.moments.indices { g.moments[i].notes = [] } }
    knowledge = g
  }
  mutating func resetLearning() {
    cognition?.feedback=false
    cognition?.hidden=[]
    sessions = []
    preferences.personalize = false
    var g = graph
    g.events = []
    g.muted = []
    g.accepted = [:]
    g.avoided = []
    g.moments = []
    g.recordTimeline = false
    g.edges.removeAll { $0.generated && !$0.confirmed }
    g.jobs = []
    g.morning = false
    g.clockPreference = false
    for id in g.nodes.keys { g.nodes[id]?.visited = nil }
    knowledge = g
    reconcile()
  }
}

extension Memory {
 var libraryGraph:KnowledgeGraphStore {
 var g=graph
 var pairs=Set(g.edges.map(\.pair))
 for task in tasks where g.nodes[task.id] != nil {
 for id in task.dependencies ?? [] where g.authorized([task.id,id]){
 let pair=Edge.key(task.id,id)
 guard !g.hidden.contains(pair),!g.rejected.contains(pair),pairs.insert(pair).inserted else{continue}
 g.edges.append(Edge(from:task.id,to:id,type:.depends,evidence:"Prerequisite selected in Tasks",strength:1,confirmed:true))
 }
 }
 return g
 }
}
