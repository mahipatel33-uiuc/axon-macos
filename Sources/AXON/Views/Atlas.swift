import SwiftUI

struct SheetFrame<Content: View>: View {
  let title: String
  @ObservedObject var m: Companion
  @ViewBuilder var content: () -> Content
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(title).font(.title2.weight(.medium))
        Spacer()
        Button("Close") { m.panel = nil }.keyboardShortcut(.cancelAction)
      }
      Divider()
      ScrollView {
        VStack(alignment: .leading, spacing: 14) { content() }.frame(
          maxWidth: .infinity, alignment: .leading
        ).padding(4)
      }
    }.padding(22).frame(
      width: min(704, (NSScreen.main?.visibleFrame.width ?? 800) - 50),
      height: min(610, (NSScreen.main?.visibleFrame.height ?? 720) - 80)
    ).background(Ocean.backdrop).foregroundStyle(Ocean.pearl).preferredColorScheme(.dark).tint(
      Ocean.accent)
  }
}
struct Atlas: View {
  @ObservedObject var m: Companion
  @State private var pinsOnly=false
  @State private var recent=false
  @State private var expanded = false
  @State private var selected: UUID?
  @State private var destination: UUID?
  @State private var relation: Relation = .related
  @State private var evidence = ""
  @State private var message = ""
  @State private var days = 0
  @State private var list = false
  @State private var all = false
  @State private var count = 9
  @State private var space: UUID?
  @State private var group = ""
  @State private var name = ""
  @State private var reason = "Revision"
  @State private var tagText = ""
  @State private var filter: Kind?
  var graph: KnowledgeGraphStore { m.data.graph }
  var engine: ThoughtPatternEngine { ThoughtPatternEngine(m.data.libraryGraph, project: m.mapProject, all: all) }
  var currentSpace: Space? { graph.spaces.first { $0.id == space } }
  var body: some View {
    SheetFrame(title: "Second Brain · Thought Pattern Mapping", m: m) {
      if m.newNode != nil {
        form
      } else {
        toolbar
        TaskFlow {
          Button("Pinned"){pinsOnly.toggle()}.buttonStyle(TaskButton(selected:pinsOnly))
          Button("Recently visited"){recent.toggle()}.buttonStyle(TaskButton(selected:recent))
          if m.data.canLearn && !m.temporary {Button("Behavioral insights"){m.panel = .access}}
        }
        if let j=m.notebook {SharedExcerpt(j:j,m:m,query:m.query)}
        if !message.isEmpty { Text(message).foregroundStyle(Ocean.foam) }
        results(engine)
      }
    }.onAppear {
      if m.mapRequest=="unfinished" {days=30;filter = .idea}
      list = m.mapRequest != "map"
      all = m.mapRequest == "projects" && graph.cross
      if m.mapRequest == "projects" && !graph.cross {
        message = "Cross-project connections are off. Review Sources to change this."
      }
      if m.mapRequest == "inspect" {
        message = "Select an item to inspect its source or remove it."
      }
      if m.mapRequest.hasPrefix("space ") {
        let requested = String(m.mapRequest.dropFirst(6))
        let matches = graph.spaces.filter { $0.name.localizedCaseInsensitiveContains(requested) }
        if matches.count == 1 { space = matches.first?.id; list = false }
        else { message = "Choose a saved space. There was no unique match." }
      }
      if m.mapRequest.hasPrefix("create-space ") {
        name = String(m.mapRequest.dropFirst(13))
        message = "Review the name under Spaces and choose Create."
      }
      if m.mapRequest == "decisions" { filter = .decision }
      if m.mapRequest == "unfinished" { filter = .idea }
    }
  }
  var toolbar: some View {
    Group {
      HStack {
        TextField("Search authorized memory", text: $m.query)
        Button(list ? "Map" : "List") { list.toggle() }
        Button("Add") { edit(Node(title: "", project: m.mapProject)) }
        Button("Sources") { m.panel = .access }
      }
      HStack {
        ProjectPicker(m: m, selection: $m.mapProject).disabled(all).onChange(of: m.mapProject) {
          clear()
        }
        if graph.cross { Toggle("All projects", isOn: $all).onChange(of: all) { clear() } }
        Picker("Period", selection: $days) {
          Text("Any time").tag(0)
          Text("Week").tag(7)
          Text("Month").tag(30)
          Text("Year").tag(365)
        }.labelsHidden().accessibilityLabel("Time period")
        Picker("Kind", selection: $filter) {
          Text("All kinds").tag(nil as Kind?)
          ForEach(Kind.allCases, id: \.self) { k in Text(k.rawValue).tag(Optional(k)) }
        }.labelsHidden().accessibilityLabel("Memory type")
      }
      DisclosureGroup("Spaces and arrangement") {
        VStack(alignment: .leading) {
          HStack {
            Picker("Space", selection: $space) {
              Text("Full map").tag(nil as UUID?)
              ForEach(graph.spaces) { s in Text(s.name).tag(Optional(s.id)) }
            }
            TextField("New space name", text: $name)
            Button("Create") {
              let s = Space(name: name.trim)
              m.data.graph.spaces.append(s)
              space = s.id
              name = ""
            }.disabled(name.trim.isEmpty)
          }
          if let i = index {
            Text(
              "Select an item on the full map, choose a space, then add it. Drag items to save their positions."
            ).font(.caption)
            HStack {
              TextField("Group name", text: $group)
              Button("Add or group selection") {
                guard let id = selected else { return }
                var s = graph.spaces[i]
                s.groups[id] = group.trim
                if s.positions[id] == nil {
                  s.positions[id] = MapCanvas.location(s.positions.count)
                }
                m.data.graph.spaces[i] = s
              }.disabled(selected == nil)
              Button("Remove from space") {
                if let id = selected {
                  m.data.graph.spaces[i].positions[id] = nil
                  m.data.graph.spaces[i].groups[id] = nil
                }
              }.disabled(selected == nil)
            }
            HStack {
              Button("Arrange by group") {
                if m.confirm("Replace this space’s saved positions?", "Arrange") {
                  var s = graph.spaces[i]
                  for (j, id) in s.positions.keys.sorted(by: {
                    (s.groups[$0] ?? "") < (s.groups[$1] ?? "")
                  }).enumerated() { s.positions[id] = MapCanvas.location(j) }
                  m.data.graph.spaces[i] = s
                }
              }
              Button("Delete space") {
                if m.confirm("Delete the layout and keep all items?", "Delete") {
                  m.data.graph.spaces.remove(at: i)
                  space = nil
                }
              }
            }
          }
        }.padding(6)
      }
    }
  }
  var index: Int? { graph.spaces.firstIndex { $0.id == space } }
  func clear() {
    expanded = false
    selected = nil
    destination = nil
    message = ""
    count = 9
  }
  func select(_ n: Node) {
    expanded = false
    selected = n.id
    destination = nil
    evidence = ""
    message = ""
    if m.data.preferences.personalize && m.data.preferences.retention > 0 {
      m.data.graph.events.append(
        Observation(subject: n.id, event: "view", session: m.data.active?.id))
      m.data.graph.nodes[n.id]?.visited = Date()
    }
  }
  @ViewBuilder func results(_ e: ThoughtPatternEngine) -> some View {
    let hits = LivingMemoryEngine(engine: e).search(m.query, context: m.mapProject).filter { n, _ in
      (!pinsOnly || n.pinned) && (!recent || n.visited != nil) && (filter == nil || n.kind == filter) && (m.mapRequest != "unfinished" || !n.resolved)
        && (days == 0 || n.touched.timeIntervalSinceNow >= -Double(days) * 86400)
        && (currentSpace == nil || currentSpace?.positions[n.id] != nil)
    }.sorted{ a,b in recent && (a.0.visited ?? .distantPast) > (b.0.visited ?? .distantPast) }

    let chosen = selected.flatMap { e.records[$0] }
    let links = chosen.map { e.neighbors($0.id) } ?? []
    let related = Set(links.compactMap { edge in selected.flatMap { edge.other($0) } })
    let nodes = Array(
      hits.lazy.map { $0.0 }.filter { !expanded || $0.id == selected || related.contains($0.id) }
        .prefix(count))
    if expanded { Button("Show all matches") { expanded = false } }
    if m.mapRequest == "topics" {
      patterns(e)
    } else {
      DisclosureGroup("Recurring topics and ideas") { patterns(e) }
    }
    if nodes.isEmpty {
      Text("No matches in this scope. Add an idea, select a project or authorize sources.")
        .foregroundStyle(Ocean.muted)
    } else if list {
      ForEach(nodes) { n in
        Button {
          select(n)
        } label: {
          HStack {
            Text(n.pinned ? "★ " + n.label : n.label).lineLimit(1)
            Spacer()
            Text(n.scope.rawValue + " · " + n.kind.rawValue).foregroundStyle(Ocean.muted)
          }
        }.buttonStyle(.plain).foregroundStyle(n.id == selected ? Ocean.accent : Ocean.pearl)
      }
    } else {
      MapCanvas(
        nodes: nodes, edges: e.initialLinks(nodes), selected: selected, space: currentSpace,
        choose: select, save: { s in if let i = index { m.data.graph.spaces[i] = s } }
      ).id(space)
    }
    if links.count > count { Button("Show more connections") { count += 9 } }
    if hits.count > count { Button("Show more (\(hits.count-count) remaining)") { count += 9 } }
    if !list && !nodes.isEmpty {
      Text(
        "Solid links are confirmed. Dashed links are possible connections. Select an item for evidence."
      ).font(.caption).foregroundStyle(Ocean.muted)
    }
    if let n = chosen { detail(n, e, links, hits.first { $0.0.id == n.id }?.1 ?? n.source) }
  }
  @ViewBuilder func patterns(_ e: ThoughtPatternEngine) -> some View {
    let themes = e.themes()
    VStack(alignment: .leading, spacing: 8) {
      Text("Repeated terms across authorized items in scope").font(.caption)
      ForEach(e.emerging().prefix(3), id: \.self) { text in
        Text("Emerging term · " + text).font(.caption)
      }
      if themes.isEmpty { Text("No repeated terms yet.") }
      ForEach(themes.prefix(8), id: \.0) { t in Button("\(t.0) · \(t.1) items") { m.query = t.0 } }
      let visits = Dictionary(
        grouping: graph.events.filter { $0.event == "view" && e.records[$0.subject] != nil },
        by: \.subject)
      ForEach(visits.keys.filter { (visits[$0]?.count ?? 0) >= 3 }.sorted().prefix(5), id: \.self) {
        id in
        if let n = e.records[id] { Button("Revisited · " + n.label) { select(n) } }
      }
      ForEach(
        e.records.values.filter {
          !$0.resolved && ($0.kind == .question || ($0.kind == .idea && $0.text.count < 40))
        }.sorted { $0.touched > $1.touched }.prefix(4)
      ) { n in Button("Open \(n.kind.rawValue) · " + n.label) { select(n) } }
    }.padding(4)
  }
  func edit(_ n: Node) {
    tagText = n.tags.joined(separator: ", ")
    m.newNode = n
  }
  @ViewBuilder func detail(_ n: Node, _ e: ThoughtPatternEngine, _ links: [Edge], _ why: String)
    -> some View
  {
    Divider()
    Text(n.source).font(.caption).foregroundStyle(Ocean.foam)
    if n.scope == .tasks,let task=m.data.tasks.first(where:{$0.id==n.id}) {
      Button("Open original task"){m.edit(task)}
    }
    if n.scope == .notes,let note=m.data.notes.first(where:{$0.id==n.id}){
      Button("Open original note"){m.note=note;m.panel = .note}
    }
    Text(n.title).font(.title3).textSelection(.enabled)
    if n.text.count > 300 {
      DisclosureGroup("Read full memory") { Text(n.text).textSelection(.enabled) }
    } else {
      Text(n.text).textSelection(.enabled)
    }
    Text(why).font(.caption).foregroundStyle(Ocean.muted).textSelection(.enabled)
    HStack {
      Button(n.pinned ? "Unpin" : "Pin") { m.data.graph.nodes[n.id]?.pinned.toggle() }
      Button("Edit") { edit(n) }
      Button("Expand related") {
        m.query = ""
        filter = nil
        days = 0
        expanded = true
        count = 9
        list = false
        message = "Select a relationship below to follow it."
      }
      Button("Forget") {
        if m.confirm(
          "Remove this memory, its links and derived briefs? Original files and AXON sources stay intact.",
          "Forget")
        {
          var g = graph
          if n.scope.mirrored { g.ignored.insert(n.id) }
          g.remove([n.id])
          m.data.graph = g
          clear()
        }
      }
      if m.data.preferences.personalize {
        Button("Helpful") { vote(n, 1) }
        Button("Not relevant") { vote(n, -1) }
      }
    }
    HStack {
      Button("Review this idea") { m.incubate("Evaluate " + n.label, n) }
      Button("Turn into task") {
        let linked = links.filter { $0.confirmed }.compactMap { $0.other(n.id) }.compactMap {
          e.records[$0]
        }
        let resource = linked.first { $0.kind == .document || $0.kind == .resource }?.label
        let issue = linked.first { $0.kind == .question || $0.kind == .problem }?.label
        var steps = [
          resource.map { "Review " + $0 } ?? "List one resource for " + n.label,
          issue.map { "Investigate " + $0 } ?? "Identify one obstacle to " + n.label,
          "Try a five-minute first step and record the result",
        ]
        if let routine = m.data.routines.first(where: { r in
          m.data.tasks.contains { $0.id == r.target && $0.project == n.project && n.project != nil }
        }) {
          steps.insert("Consider workspace · " + routine.name, at: 0)
        }
        m.draft = WorkTask(
          title: n.title, project: n.project, steps: steps.map { TaskStep(title: $0) })
        m.panel = .task
      }
    }
    if m.data.preferences.personalize && m.data.preferences.retention > 0 {
      Button("I found what I needed") {
        m.data.graph.events.append(Observation(subject: n.id, event: "retrieved"))
        message = "Retrieval recorded."
      }
    }
    if !n.revisions.isEmpty {
      DisclosureGroup("Evolution") {
        ForEach(n.revisions) { r in
          Text(r.date.formatted() + " · " + r.reason + "\n" + r.title + "\n" + r.text)
            .textSelection(.enabled)
        }
      }
    }
    connections(n, e, links)
  }
  @ViewBuilder func connections(_ n: Node, _ e: ThoughtPatternEngine, _ links: [Edge]) -> some View
  {
    if let old = graph.duplicate(n) { Text("Same title · " + old.source) }
    HStack {
      Picker("Connect with", selection: $destination) {
        Text("Choose an item").tag(nil as UUID?)
        ForEach(e.records.values.filter { $0.id != n.id }.sorted { $0.title < $1.title }) { v in
          Text(v.label).tag(Optional(v.id))
        }
      }
      Picker("Relationship", selection: $relation) {
        ForEach(Relation.allCases, id: \.self) { r in Text(r.rawValue).tag(r) }
      }.labelsHidden().accessibilityLabel("Relationship type")
    }
    if let dest = destination, let target = e.records[dest] {
      TextField("Reason for the link", text: $evidence)
      HStack {
        Button("Save link") {
          m.data.graph.link(
            Edge(
              from: n.id, to: dest, type: relation, evidence: evidence.trim, strength: 1,
              confirmed: true))
          destination = nil
        }.disabled(evidence.trim.isEmpty)
        Button("Find path") {
          let path = e.path(n.id, dest)
          message =
            path.isEmpty
            ? "No confirmed path."
            : path.compactMap { e.records[$0]?.label }.joined(separator: " → ")
        }
        if n.scope == .manual && target.scope == .manual && n.project == target.project {
          Button("Merge") {
            if m.confirm("Merge \(target.label) into \(n.label) and remove the duplicate?", "Merge")
            {
              m.data.graph.merge(n.id, dest)
              destination = nil
            }
          }
        }
      }
    }
    edgeViews(n, e, links)
  }
  @ViewBuilder func edgeViews(_ n: Node, _ e: ThoughtPatternEngine, _ links: [Edge]) -> some View {
    if links.isEmpty { Text("No supported connections yet.").foregroundStyle(Ocean.muted) }
    ForEach(links.prefix(count)) { link in
      if let other = link.other(n.id).flatMap({ e.records[$0] }) {
        VStack(alignment: .leading, spacing: 7) {
          Button((link.confirmed ? "Confirmed" : "Possible connection") + " · " + other.label) {
            select(other)
          }
          Text(link.type.rawValue + " · " + link.evidence).font(.callout)
          Text(n.source + " ↔ " + other.source).font(.caption)
          if other.kind == .idea && other.touched.timeIntervalSinceNow < -2_592_000 {
            Text("Older idea · Last touched " + other.touched.formatted()).foregroundStyle(
              Ocean.foam)
          }
          if !link.confirmed {
            Text("Compare both sources for a reusable step before combining the ideas.").font(
              .caption)
          }
          HStack {
            if !link.confirmed {
              Button("Confirm") {
                var l = link
                l.confirmed = true
                l.reinforced = Date()
                m.data.graph.link(l)
                recordLink(n, 1)
              }
            }
            Button("Edit") {
              destination = other.id
              relation = link.type
              evidence = link.evidence
            }
            Button(link.confirmed ? "Remove" : "Reject") {
              m.data.graph.reject(link, forever: false)
              if !link.confirmed { recordLink(n, 0) }
            }
            Button("Never show") { m.data.graph.reject(link, forever: true) }
          }
        }.padding(12).background(Ocean.sea, in: RoundedRectangle(cornerRadius: 12))
      }
    }
  }
  func recordLink(_ n: Node, _ value: Double) {
    if m.data.preferences.personalize && m.data.preferences.retention > 0 {
      m.data.graph.events.append(
        Observation(subject: n.id, event: "connectionReview", value: value))
    }
  }
  func vote(_ n: Node, _ value: Double) {
    if m.data.preferences.retention > 0 {
      m.data.graph.events.append(Observation(subject: n.id, event: "relevance", value: value))
      message = "Feedback saved."
    }
  }
  @ViewBuilder var form: some View {
    if let original = m.newNode {
      let b = Binding(get: { m.newNode ?? original }, set: { m.newNode = $0 })
      Group {
        if original.scope == .manual {
          TextField("Title", text: b.title)
          TextEditor(text: b.text).frame(height: 110).accessibilityLabel("Details")
          Picker("Type", selection: b.kind) {
            ForEach(Kind.allCases, id: \.self) { k in Text(k.rawValue).tag(k) }
          }
          ProjectPicker(m: m, selection: b.project)
          TextField("Revision reason", text: $reason)
        } else {
          Text(original.source)
          Text("Edit source text in its original location.")
        }
        TextField("Tags separated by commas", text: $tagText)
        Stepper("Importance · \(original.importance)", value: b.importance, in: 0...5)
        Toggle("Pinned", isOn: b.pinned)
        Toggle("Resolved", isOn: b.resolved)
        Toggle("Exclude from retrieval and analysis", isOn: b.excluded)
        if graph.duplicate(original) != nil {
          Text("An item has this title. You can merge manual items after saving.")
        }
        HStack {
          Button("Save memory") {
            var n = original
            n.tags = tagText.split(separator: ",").map { String($0).trim }.filter { !$0.isEmpty }
            var g = graph
            g.put(n, reason: reason)
            if g.semantic { g.nodes[n.id]?.embedding = SemanticSearchService.vector(n.content) }
            m.data.graph = g
            m.mapProject = n.project
            m.newNode = nil
            selected = n.id
            m.query = ""
            filter = nil
          }.disabled(original.title.trim.isEmpty || !graph.allows(original.project))
          Button("Cancel") { m.newNode = nil }
        }
      }
    }
  }
}

private struct SharedExcerpt:View {
 @ObservedObject var j:JournalSession
 @ObservedObject var m:Companion
 let query:String
 var body:some View{
 if j.sharing {
 VStack(alignment:.leading,spacing:6){
 HStack{Text("Journal selection · temporary").foregroundStyle(Ocean.foam);Spacer();Button("Revoke"){j.revokeExcerpt()}}
 if let text=j.excerpt(matching:query){
   Text(text)
   if m.data.policy.memory && !m.temporary {
     Menu("Link inside encrypted page…") {
       ForEach(m.data.personal ?? []) { fact in
         Button(fact.text) {
           if m.confirm("Link this selection to " + fact.text + "? Replaces this page’s previous link. Only the unlocked current page shows the excerpt in Second Brain. Editing the body removes the link. No copy in personal memory.", "Link"),
              m.data.policy.memory, !m.temporary, j.excerpt(matching:query) == text {
             j.attempt {try j.linkSelection(to:fact.id,confirmed:true)}
           }
         }
       }
     }.disabled((m.data.personal ?? []).isEmpty)
   }
 }else{Text("No accessible match.")}
 }.padding(12).taskSurface()
 }
 if let id=j.currentID, let key=j.entry(id)?.linkedMemory {
   VStack(alignment:.leading){
     if m.data.policy.memory && !m.temporary, let fact=m.data.personal?.first(where:{$0.id==key}),
        let text=j.linkedText(key), query.trim.isEmpty || text.localizedCaseInsensitiveContains(query.trim) || fact.text.localizedCaseInsensitiveContains(query.trim) {
       Text("Unlocked page · " + fact.text).bold()
       Text(text)
     }
     Button("Remove this page’s memory link"){j.attempt{try j.unlinkSelection()}}
   }.padding(12).taskSurface()
 }
 }
}
