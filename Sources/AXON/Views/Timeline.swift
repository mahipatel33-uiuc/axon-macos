import SwiftUI

struct TimelineViewAX: View {
  @ObservedObject var m: Companion
  @State var search = ""
  @State var compare: UUID?
  @State var period = true
  var body: some View {
    SheetFrame(title: "Context Time Machine", m: m) {
      Text("Restore the selected workspace. Document contents and versions stay unchanged.")
        .foregroundStyle(Ocean.muted)
      TextField("Search tasks, projects and progress", text: $search)
      let interval = ContextTimelineEngine.interval(m.mapRequest)
      if let interval {
        Toggle(
          "Limit to " + interval.start.formatted(date: .abbreviated, time: .omitted) + " – "
            + interval.end.addingTimeInterval(-1).formatted(date: .abbreviated, time: .omitted),
          isOn: $period)
      }
      Button("Bookmark current context") { m.capture(true) }.disabled(
        m.current == nil || !m.data.graph.allows(m.current?.project))
      let items = m.data.graph.moments.filter { s in
        let project = m.data.projects.first { $0.id == s.project }?.name ?? ""
        let text = [s.title, s.next, s.last, project].joined(separator: " ")
        return (!period || interval?.contains(s.date) != false)
          && (search.isEmpty || text.localizedCaseInsensitiveContains(search))
      }
      if items.isEmpty {
        Text("No saved snapshots match. Automatic capture is optional in Sources.")
      }
      ForEach(items) { s in
        VStack(alignment: .leading, spacing: 8) {
          Text(s.title + " · " + s.date.formatted()).font(.headline)
          Text([s.last, s.next].filter { !$0.isEmpty }.joined(separator: " → "))
          if let secs = s.remaining { Text("\(secs) seconds remained").font(.caption) }
          ForEach(
            m.data.notes.filter {
              s.notes.contains($0.id) && $0.project == s.project && m.data.graph.nodes[$0.id] != nil
            }
          ) { n in Text(n.text).lineLimit(2) }
          if let a = m.data.graph.moments.first(where: { $0.id == compare }),
            a.id != s.id && (a.project == s.project || m.data.graph.cross)
          {
            Text(ContextTimelineEngine.compare(a, s)).foregroundStyle(Ocean.foam)
          }
          HStack {
            Button(compare == s.id ? "Stop comparing" : "Compare") {
              compare = compare == s.id ? nil : s.id
            }
            Button(s.bookmark ? "Unbookmark" : "Bookmark") {
              if let i = m.data.graph.moments.firstIndex(where: { $0.id == s.id }) {
                m.data.graph.moments[i].bookmark.toggle()
              }
            }
            if m.data.tasks.contains(where: { $0.id == s.task && !$0.done }) {
              Button("Return to task") {
                m.selectTask(s.task)
                m.recover()
              }
            }
            if !s.resources.isEmpty {
              Button("Preview") {
                m.preview(
                  WorkspaceOffer(
                    id: s.id, title: s.title, reason: s.date.formatted(), resources: s.resources))
              }
            }
            Button("Delete") {
              if m.confirm("Delete this snapshot?", "Delete") {
                m.data.graph.moments.removeAll { $0.id == s.id }
              }
            }
          }
        }.padding(14).background(Ocean.sea, in: RoundedRectangle(cornerRadius: 14))
      }
    }.onAppear {
      if m.mapRequest.contains("research") {
        search = "research"
      } else if m.mapRequest.contains("coding") {
        search = "coding"
      }
    }
  }
}
struct WorkspacePreview: View {
  @ObservedObject var m: Companion
  var body: some View {
    SheetFrame(title: "Review workspace", m: m) {
      if let offer = m.workspace {
        Text(offer.title + " · " + offer.reason)
        Resources(list: $m.previewResources)
        Text("Remove anything you don’t want to open. Only these items will be requested.").font(
          .caption)
        HStack {
          Button("Open selected") {
            m.panel = nil
            m.suggestion = nil
            m.execute(m.previewResources, id: offer.id, ask: true)
          }.disabled(m.previewResources.isEmpty)
          Button("Save as routine") {
            m.routine = WorkspaceRoutine(resources: m.previewResources, target: m.current?.id)
            m.panel = .routine
          }
          Button("Dismiss") {
            m.panel = nil
            m.suggestion = nil
          }
          Button("Never suggest") {
            m.data.graph.avoided.insert(offer.signature)
            m.panel = nil
            m.suggestion = nil
          }
        }
      }
    }
  }
}
