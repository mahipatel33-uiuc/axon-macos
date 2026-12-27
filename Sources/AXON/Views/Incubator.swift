import SwiftUI

struct Incubator: View {
  @ObservedObject var m: Companion
  @State var objective = ""
  @State var search = ""
  @State var selected = Set<UUID>()
  @State var tools: Set<String> = [
    "Connections", "Gaps and conflicts", "Questions", "Perspectives",
  ]
  @State var roles = Set<String>()
  @State var minutes = 15
  @State var budget = 12000
  @State var all = false
  @State var create = true
  var g: KnowledgeGraphStore { m.data.graph }
  func toggle(_ title: String, _ items: Binding<Set<String>>) -> some View {
    Toggle(
      title,
      isOn: Binding(
        get: { items.wrappedValue.contains(title) },
        set: { v in
          var set = items.wrappedValue
          if v { set.insert(title) } else { set.remove(title) }
          items.wrappedValue = set
        }))
  }
  var body: some View {
    SheetFrame(title: "Incubation and review", m: m) {
      Text(
        "Local rules only. Generative AI and literature search are unavailable. No network requests or code execution."
      ).foregroundStyle(Ocean.muted)
      DisclosureGroup("New assignment", isExpanded: $create) {
        VStack(alignment: .leading, spacing: 12) {
          TextField("What would you like to investigate?", text: $objective, axis: .vertical)
          HStack {
            ProjectPicker(m: m, selection: $m.mapProject).disabled(all).onChange(of: m.mapProject) {
              selected = []
            }
            if g.cross { Toggle("Across projects", isOn: $all).onChange(of: all) { selected = [] } }
          }
          TextField("Filter source titles", text: $search)
          let sources = g.visible(m.mapProject, all: all).filter {
            search.isEmpty || $0.title.localizedCaseInsensitiveContains(search)
          }.sorted { $0.title < $1.title }
          if sources.isEmpty {
            Text("No materials here. Add a memory or authorize a source first.")
          }
          ForEach(sources.prefix(50)) { n in
            Toggle(
              n.label + " · " + n.source,
              isOn: Binding(
                get: { selected.contains(n.id) },
                set: { on in if on { selected.insert(n.id) } else { selected.remove(n.id) } })
            ).disabled(selected.count >= 12 && !selected.contains(n.id))
          }
          if sources.count > 50 { Text("Showing 50 matches. Narrow the filter to find more.") }
          Text("Authorized checks · \(selected.count) selected items").font(.headline)
          ForEach(LocalRules.options, id: \.self) { t in toggle(t, $tools) }
          if tools.contains("Perspectives") {
            DisclosureGroup("Review lenses · \(roles.count) selected") {
              ForEach(Perspective.allCases, id: \.rawValue) { p in toggle(p.rawValue, $roles) }
            }
          }
          Stepper("Finish within \(minutes) min", value: $minutes, in: 1...120)
          Stepper("Up to \(budget) source characters", value: $budget, in: 1000...48000, step: 1000)
          Text(
            "One local pass. Work waits while the app is closed, the Mac sleeps or power limits apply. The deadline continues."
          ).font(.caption)
          Button("Queue local review") {
            let job = Assignment(
              objective: objective.trim, sources: selected.sorted(), tools: tools,
              perspectives: roles, deadline: Date().addingTimeInterval(Double(minutes * 60)),
              budget: budget)
            m.data.graph.jobs.insert(job, at: 0)
            create = false
            selected = []
            objective = ""
          }.buttonStyle(ActionStyle(primary: true)).disabled(
            objective.trim.isEmpty || tools.isEmpty || !g.authorized(Array(selected))
              || (tools.contains("Perspectives") && roles.isEmpty))
        }.padding(10)
      }
      ForEach(g.jobs) { job in
        VStack(alignment: .leading, spacing: 10) {
          Text(job.objective).font(.headline)
          Text(job.state.rawValue + " · " + job.provider + " · " + job.deadline.formatted())
          if [.queued, .running].contains(job.state) {
            if ProcessInfo.processInfo.thermalState.rawValue >= 2 {
              Text("Waiting for the Mac to cool down.")
            } else if ProcessInfo.processInfo.isLowPowerModeEnabled && m.workerID != job.id {
              Text("Low Power Mode has paused automatic processing.")
              Button("Review now · up to 4,000 characters") { m.shortReview(job.id) }
            }
            Button("Cancel processing") {
              var graph = g
              IncubationJobManager.cancel(job.id, in: &graph)
              m.data.graph = graph
              if m.workerID == job.id { m.worker?.cancel() }
            }
          }
          if !job.brief.isEmpty {
            DisclosureGroup("Read brief") {
              Text(job.brief).textSelection(.enabled).frame(
                maxWidth: .infinity, alignment: .leading)
            }
          }
          Button("Delete assignment") {
            if m.confirm("Remove this assignment and brief?", "Delete") {
              m.data.graph.jobs.removeAll { $0.id == job.id }
            }
          }
        }.padding(14).background(Ocean.sea, in: RoundedRectangle(cornerRadius: 14))
      }
    }.onAppear {
      let q = m.mapRequest
      objective = ["briefs", "incubate", "review idea"].contains(q) ? "" : q
      roles = Perspective.requested(q)
      if q.lowercased().contains("code") { tools.insert("Code checks") }
      if let id = m.reviewSource, g.nodes[id] != nil { selected = [id] }
      create = q != "briefs" || g.jobs.isEmpty
    }
  }
}
