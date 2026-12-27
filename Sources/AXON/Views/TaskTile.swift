import SwiftUI

struct TaskTile: View {
  @ObservedObject var m: Companion
  let t: WorkTask
  let toggle: () -> Void, remove: () -> Void
  @State private var hover = false
  @State private var actions = false
  @State private var reschedule = false
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .center, spacing: 11) {
        TaskCheck(done: t.done, action: toggle)
        Button {
          m.edit(t)
        } label: {
          Text(t.title).font(.system(size: 15, weight: .medium)).strikethrough(t.done)
            .foregroundStyle(t.done ? Ocean.muted : Ocean.pearl)
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain)
        if hover || actions || reschedule {
          if !t.done { action("play.fill", "Start focus") { m.focusOn(t) } }
          action("pencil", "Edit") { m.edit(t) }
          action("calendar", "Reschedule") { reschedule.toggle() }
            .popover(isPresented: $reschedule) {
              VStack {
                DatePicker(
                  "Planned date",
                  selection: Binding(get: { t.planned ?? Date() }, set: { schedule($0) }),
                  displayedComponents: .date
                ).datePickerStyle(.graphical)
                HStack {
                  Button("Today") { schedule(Date()) }
                  Button("Tomorrow") {
                    schedule(Calendar.current.date(byAdding: .day, value: 1, to: Date()))
                  }
                  Button("No date") { schedule(nil) }
                }
              }.padding().background(Ocean.navy)
            }
          action("doc.on.doc", "Duplicate") { m.edit(t.copyForReview()) }
          action("trash", "Delete", remove)
        }
        action("ellipsis", "Task actions") { actions.toggle() }
      }
      TaskFlow(gap: 10) {
        if m.data.selected == t.id {
          Label("Current focus", systemImage: "scope").foregroundStyle(Ocean.foam)
        }
        if !t.category.isEmpty { Label(t.category, systemImage: WorkTask.icon(t.category)) }
        if let p = m.data.projects.first(where: { $0.id == t.project }) {
          Label(p.name, systemImage: "folder")
        }
        if let n = t.priority {
          Label(n == 1 ? "High" : n == -1 ? "Low" : "Normal", systemImage: "flag.fill")
            .foregroundStyle(n == 1 ? Ocean.foam : Ocean.muted)
        }
        if let block=t.blocks?.first(where:{$0.end>m.now}){Label(block.start.formatted(date:.abbreviated,time:.shortened),systemImage:"calendar.badge.clock")} else if let date = t.planned {
          Label(date.formatted(.dateTime.month().day()), systemImage: "calendar")
        }
        if let date = t.deadline {
          Label(
            "Due " + date.formatted(.dateTime.month().day()), systemImage: "calendar.badge.clock")
        }
        if let n = t.estimate { Label("\(n) min", systemImage: "clock") }
        if !t.steps.isEmpty {
          Label("\(t.steps.filter(\.done).count)/\(t.steps.count)", systemImage: "checklist")
        }
        let seconds = Int(m.data.worked(t, at: m.now))
        if seconds > 0 { Label("\(seconds/60)m \(seconds%60)s active", systemImage: "timer") }
      }.font(.caption).foregroundStyle(Ocean.muted).padding(.leading, 32).allowsHitTesting(false)
    }.padding(13)
      .background { Color.clear.contentShape(Rectangle()).onTapGesture { m.edit(t) } }
      .taskSurface(
        hover ? Ocean.teal : Ocean.marine,
        border: hover || m.data.selected == t.id ? Ocean.accent.opacity(0.65) : Ocean.line
      )
      .onHover { hover = $0 }
      .contextMenu {
        if !t.done {
          Button("Choose for Current Focus") { m.selectTask(t.id) }
          Button("Start focus") { m.focusOn(t) }
        }
        Button("Edit") { m.edit(t) }
        Button("Duplicate") { m.edit(t.copyForReview()) }
        Button("Delete", role: .destructive, action: remove)
      }
  }
  func schedule(_ date: Date?) {
    var edited = t
    edited.planned = date
    m.saveBoardTask(edited)
    reschedule = false
  }
  func action(_ icon: String, _ label: String, _ perform: @escaping () -> Void) -> some View {
    Button(action: perform) { Image(systemName: icon) }.buttonStyle(TaskButton(quiet: true)).help(
      label
    ).accessibilityLabel(label)
  }
}
