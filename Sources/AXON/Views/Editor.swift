import SwiftUI

struct Editor: View {
  @ObservedObject var m: Companion
  @State private var project = ""
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(title).font(.title2.weight(.medium))
        Spacer()
        Button("Close") { m.panel = nil }.keyboardShortcut(.cancelAction)
      }
      Divider()
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          switch m.panel {
          case .notes: notes
          case .note: note
          case .focus: focus
          case .checkpoint: checkpoint
          case .routines: routines
          case .routine: routine
          case .history: history
          case .reminder: reminder
          case .search: search
          case .projects: projects
          default: EmptyView()
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(5)
      }
    }.padding(22).frame(width: 490, height: 445).background(Ocean.navy).preferredColorScheme(.dark)
      .tint(Ocean.accent)
  }
  var title: String {
    switch m.panel {
    case .tasks: return "Tasks"
    case .task: return "Task details"
    case .notes: return "Notes"
    case .note: return "Quick note"
    case .focus: return "Focus session"
    case .checkpoint: return "Save your place"
    case .routines: return "Workspace routines"
    case .routine: return "Workspace details"
    case .history: return "Local activity"
    case .reminder: return "Reminder"
    case .search: return "Search memory"
    default: return "Projects"
    }
  }
  func matches(_ text: String) -> Bool {
    m.query.isEmpty || text.localizedCaseInsensitiveContains(m.query)
  }
  func taskRow(_ item: WorkTask) -> some View {
    HStack {
      Text(item.title).strikethrough(item.done)
      Spacer()
      if !item.done {
        Button("Choose") {
          m.selectTask(item.id)
        }
      }
      Button("Edit") { m.edit(item) }
    }
  }
  func minutes(_ value: Binding<Int?>, _ label: String) -> some View {
    HStack {
      Toggle(
        label,
        isOn: Binding(
          get: { value.wrappedValue != nil },
          set: { value.wrappedValue = $0 ? m.data.preferences.minutes : nil }))
      if let n = value.wrappedValue {
        Stepper(
          "\(n) min", value: Binding(get: { n }, set: { value.wrappedValue = $0 }), in: 1...240)
      }
    }
  }
  var focus: some View {
    Group {
      Text(m.current?.title ?? "Open focus").font(.title3)
      Stepper("\(m.minutes) minutes", value: $m.minutes, in: 1...240)
      if let rec = BehavioralPreference.typical(m.data) {
        Text(
          "The median of your last \(rec.count) completed sessions in this category is \(rec.minutes) minutes."
        )
        Button("Use \(rec.minutes) minutes") { m.minutes = rec.minutes }
      }
      Button("Start focus") { m.start(m.minutes) }.buttonStyle(ActionStyle(primary: true))
      if m.data.active != nil {
        Button(m.isRunning ? "Pause" : "Resume") {
          m.panel = nil
          if m.isRunning { m.pause() } else { m.resume() }
        }
        Button("Stop session") { m.stop() }
      }
    }
  }
  var checkpoint: some View {
    Group {
      TextField("Where did you leave off?", text: $m.context.last, axis: .vertical)
      TextField("What should you do next?", text: $m.context.next, axis: .vertical)
      Resources(list: $m.context.resources)
      Button("Save progress") {
        if let i = m.data.tasks.firstIndex(where: { $0.id == m.data.selected }) {
          m.context.timestamp = Date()
          m.data.tasks[i].saved = m.context
          m.capture()
          m.log("Your progress has been saved.")
        }
        m.panel = nil
      }
    }
  }
  var notes: some View {
    Group {
      Button("New note") {
        m.note = QuickNote(text: "", project: m.current?.project)
        m.panel = .note
      }
      ForEach(
        m.data.notes.sorted { $0.project == m.current?.project && $1.project != m.current?.project }
      ) { n in noteRow(n) }
    }
  }
  func noteRow(_ n: QuickNote) -> some View {
    Button {
      m.note = n
      m.panel = .note
    } label: {
      VStack(alignment: .leading) {
        if let p = m.data.projects.first(where: { $0.id == n.project }) {
          Text(p.name).foregroundStyle(Ocean.foam)
        }
        Text(n.text).lineLimit(4)
      }
    }.buttonStyle(.plain)
  }
  var note: some View {
    Group {
      TextEditor(text: $m.note.text).frame(height: 170)
      ProjectPicker(m: m, selection: $m.note.project)
      HStack {
        Button("Save note") {
          var d = m.data
          d.notes.removeAll { $0.id == m.note.id }
          d.notes.insert(m.note, at: 0)
          m.data = d
          m.panel = .notes
        }.disabled(m.note.text.trim.isEmpty)
        Button("Delete", role: .destructive) {
          if m.confirm("Delete this note?", "Delete") {
            m.data.notes.removeAll { $0.id == m.note.id }
            m.panel = .notes
          }
        }
      }
    }
  }
}
extension Editor {
  var projects: some View {
    Group {
      HStack {
        TextField("Project name", text: $project)
        Button("Create") {
          m.data.projects.append(Project(name: project.trim))
          project = ""
        }.disabled(project.trim.isEmpty)
      }
      ForEach($m.data.projects) { $p in
        HStack {
          TextField("Name", text: $p.name)
          Button("Delete", role: .destructive) {
            let id = p.id
            if m.confirm("Remove this project? Tasks and notes will remain.", "Remove") {
              var d = m.data
              if d.graph.privateProjects.contains(id) {
                d.graph.ignored.formUnion(
                  d.tasks.filter { $0.project == id }.map(\.id)
                    + d.notes.filter { $0.project == id }.map(\.id))
              }
              for node in d.graph.nodes.values where node.project == id && !node.scope.mirrored {
                var item = node
                item.project = nil
                item.excluded = true
                d.graph.put(item)
              }
              for i in d.tasks.indices where d.tasks[i].project == id { d.tasks[i].project = nil }
              for i in d.notes.indices where d.notes[i].project == id { d.notes[i].project = nil }
              d.projects.removeAll { $0.id == id }
              m.data = d
            }
          }
        }
      }
    }
  }
  var routines: some View {
    Group {
      Button("Create routine") {
        m.routine = WorkspaceRoutine()
        m.panel = .routine
      }
      ForEach(m.data.routines) { r in
        HStack {
          Text(r.name)
          Spacer()
          Button("Edit") {
            m.routine = r
            m.panel = .routine
          }
          Button("Run") {
            m.panel = nil
            m.run(r)
          }
        }
      }
    }
  }
  func taskPicker(_ label: String, _ selection: Binding<UUID?>) -> some View {
    Picker(label, selection: selection) {
      Text("None").tag(nil as UUID?)
      ForEach(m.data.tasks) { t in Text(t.title).tag(Optional(t.id)) }
    }
  }
  var routine: some View {
    Group {
      TextField("Workspace name", text: $m.routine.name)
      Resources(list: $m.routine.resources)
      taskPicker("Also run on completion of", $m.routine.trigger)
      taskPicker("Switch to task", $m.routine.target)
      minutes($m.routine.minutes, "Offer focus")
      Toggle("Ask before running", isOn: $m.routine.confirm)
      Text("Say an unused phrase as the name, or use run followed by the name. Only one routine can use each completion trigger.").font(
        .caption)
      HStack {
        Button("Save routine") {
          if CommandPlan().steps(m.routine.name) != [.unsupported],
            !m.data.routines.contains(where: { $0.id == m.routine.id && $0.name == m.routine.name }) {
            m.notify("That phrase already has a command. Choose another name.")
            return
          }
          if m.data.routines.contains(where: {
            $0.id != m.routine.id
              && ($0.name.caseInsensitiveCompare(m.routine.name.trim) == .orderedSame
                || ($0.trigger != nil && $0.trigger == m.routine.trigger))
          }) {
            m.notify("That name or trigger is already used.")
            return
          }
          if !m.routine.confirm
            && !m.confirm(
              "Allow this routine to open the selected items without asking each time?", "Allow")
          {
            return
          }
          m.routine.name = m.routine.name.trim
          var d = m.data
          d.routines.removeAll { $0.id == m.routine.id }
          d.routines.append(m.routine)
          m.data = d
          m.panel = .routines
        }.disabled(
          m.routine.name.trim.isEmpty
            || (m.routine.resources.isEmpty && m.routine.minutes == nil && m.routine.target == nil))
        if m.data.routines.contains(where: { $0.id == m.routine.id }) {
          Button("Delete", role: .destructive) {
            if m.confirm("Delete this routine?", "Delete") {
              m.data.routines.removeAll { $0.id == m.routine.id }
              m.panel = .routines
            }
          }
        }
      }
    }
  }
  var history: some View {
    Group {
      Button("Clear activity and command history") {
        if m.confirm("Clear logs?", "Clear") {
          m.data.history = []
          m.data.commands = []
        }
      }
      ForEach((m.data.commands + m.data.history).sorted { $0.date > $1.date }) { entry in
        Text(entry.date.formatted() + " · " + entry.text)
      }
    }
  }
  var reminder: some View {
    Group {
      TextField("Remind me to…", text: $m.reminder.title)
      DatePicker("When", selection: $m.reminder.due)
      Text("AXON shows reminders while running and checks overdue items at launch.")
      HStack {
        Button("Save reminder") {
          m.reminder.presented = false
          var d = m.data
          d.reminders.removeAll { $0.id == m.reminder.id }
          d.reminders.append(m.reminder)
          m.data = d
          m.panel = nil
          m.log("Reminder saved.")
        }.disabled(m.reminder.title.trim.isEmpty || m.reminder.due <= m.now)
        if m.data.reminders.contains(where: { $0.id == m.reminder.id }) {
          Button("Dismiss reminder") {
            m.data.reminders.removeAll { $0.id == m.reminder.id }
            m.panel = nil
          }
        }
      }
    }
  }
  var search: some View {
    Group {
      TextField("Search tasks, steps, notes and reminders", text: $m.query)
      ForEach(
        m.data.tasks.filter { t in
          matches(
            ([t.title, t.category, t.saved?.last ?? "", t.saved?.next ?? ""] + t.steps.map(\.title))
              .joined(separator: " "))
        }
      ) { taskRow($0) }
      ForEach(m.data.notes.filter { matches($0.text) }) { noteRow($0) }
      ForEach(m.data.reminders.filter { matches($0.title) }) { r in
        Button(r.title + " · " + r.due.formatted()) {
          m.reminder = r
          m.panel = .reminder
        }
      }
    }
  }
}
