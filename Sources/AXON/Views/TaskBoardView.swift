import SwiftUI

struct TaskBoardView: View {
  @ObservedObject var m: Companion
  @Environment(\.accessibilityReduceMotion) var reduced
  @State private var filter: TaskFilter = .all
  @State private var project: UUID?
  @State private var order: TaskOrder = .manual
  @State private var search = ""
  @State private var quick = ""
  @State private var quickOpen = false
  @State private var collapsed = Set<TaskGroup>()
  @State private var notice = ""
  @State private var undo: (() -> Void)?
  @State private var recommending = false
  @State private var available = 25
  @State private var skip = 0
  @State private var sorting = false
  var editing: Bool { m.panel == .task }
  var screen: CGSize =
    (NSApp.mainWindow?.screen ?? NSScreen.main)?.visibleFrame.size
    ?? CGSize(width: 960, height: 700)
  var body: some View {
    GeometryReader { g in
      HStack(spacing: 0) {
        if !editing || g.size.width >= 990 {
          dashboard.disabled(editing)
        }
        if editing {
          TaskForm(
            m: m, close: { closeForm() },
            saved: {
              closeForm()
              notice = "Task saved"
              undo = nil
            }
          )
          .id(m.draft.id).frame(width: g.size.width >= 990 ? 414 : g.size.width)
          .background(Ocean.sea).transition(.move(edge: .trailing))
        }
      }
    }
    .frame(
      minWidth: min(440, screen.width - 36), idealWidth: min(1130, screen.width - 54),
      maxWidth: max(440, screen.width - 30),
      minHeight: min(410, screen.height - 75), idealHeight: min(765, screen.height - 85),
      maxHeight: max(410, screen.height - 55)
    )
    .background(TaskSheetSize()).background(Ocean.backdrop).preferredColorScheme(.dark)
    .foregroundStyle(Ocean.pearl)
    .tint(Ocean.accent).buttonStyle(TaskButton())
    .animation(reduced ? nil : .easeInOut(duration: 0.18), value: editing)
    .onAppear { filter = m.todayOnly ? .today : .all }
    .onDisappear {
      m.draft = WorkTask()
      m.suggestSteps = false
    }
  }
  func closeForm() {
    m.panel = .tasks
    m.draft = WorkTask()
    m.suggestSteps = false
    quick = ""
    quickOpen = false
  }
  var dashboard: some View {
    VStack(spacing: 0) {
      HStack {
        Text("Tasks").font(.system(size: 29, weight: .semibold))
        Spacer()
        Button {
          quickOpen.toggle()
        } label: {
          Label("Quick Add", systemImage: "bolt")
        }
        .buttonStyle(TaskButton(selected: quickOpen)).keyboardShortcut("k")
        Button {
          m.edit(nil)
          if filter == .today { m.draft.planned = Date() }
          if filter == .projects { m.draft.project = project }
        } label: {
          Label("Add Task", systemImage: "plus").padding(.vertical, 3)
        }.buttonStyle(TaskButton(selected: true)).keyboardShortcut("n")
        Button {
          m.panel = nil
        } label: {
          Image(systemName: "xmark")
        }.help("Close Tasks").keyboardShortcut(.cancelAction)
      }.padding(.horizontal, 20).padding(.vertical, 15)
      if !m.error.isEmpty { Text(m.error).foregroundStyle(Ocean.foam) }
      if !notice.isEmpty {
        HStack {
          Text(notice).font(.callout)
          Spacer()
          if let undo {
            Button("Undo") {
              undo()
              self.undo = nil
              notice = ""
            }.keyboardShortcut("z")
          }
          Button("Dismiss") {
            notice = ""
            undo = nil
          }.buttonStyle(TaskButton(quiet: true))
        }.padding(.horizontal, 20).padding(.vertical, 5).background(Ocean.teal)
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if quickOpen {
            HStack {
              TextField("Homework tomorrow, high priority, 45 minutes", text: $quick).taskField()
                .onSubmit { review() }
              Button("Review") { review() }.disabled(quick.trim.isEmpty)
            }
          }
          ViewThatFits(in: .horizontal) {
            HStack(spacing: 9) { metrics }.frame(minWidth: 570)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
              metrics
            }
          }
          toolbar
          if recommending { recommendation }
          list
        }.padding(.horizontal, 20).padding(.bottom, 22)
      }
    }.frame(maxWidth: .infinity)
  }
  func review() {
    guard !quick.trim.isEmpty else { return }
    var draft = WorkTask.parse(quick, now: Date())
    if filter == .projects { draft.project = project }
    m.edit(draft)
  }
  @ViewBuilder var metrics: some View {
    metric("Total tasks", "square.stack.3d.up", m.data.tasks.count)
    metric("Completed", "checkmark.circle", m.data.tasks.filter(\.done).count)
    metric("Due this week", "calendar", m.data.dueThisWeek(m.now))
    metric("High priority", "flag.fill", m.data.tasks.filter { !$0.done && $0.priority == 1 }.count)
  }
  func metric(_ title: String, _ icon: String, _ value: Int) -> some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Text("\(value)").font(.system(size: 25, weight: .medium, design: .rounded))
          .monospacedDigit()
        Spacer()
        Image(systemName: icon).font(.system(size: 17)).foregroundStyle(Ocean.accent)
      }
      Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(Ocean.muted)
    }.padding(14).background(alignment: .bottomTrailing) {
      Surf().frame(width: 82, height: 37).opacity(0.55)
    }
    .taskSurface(Ocean.teal.opacity(0.68)).accessibilityElement(children: .combine)
  }
  var toolbar: some View {
    VStack(alignment: .leading, spacing: 12) {
      TaskFlow {
        Button("Plan & compare"){m.openAgent(Scenario(days:7),compare:true)}
        ForEach(TaskFilter.allCases, id: \.self) { f in
          Button(f.rawValue) {
            filter = f
            collapsed = []
          }.buttonStyle(TaskButton(selected: filter == f))
        }
      }
      if filter == .projects {
        TaskFlow {
          Button("All projects") { project = nil }.buttonStyle(TaskButton(selected: project == nil))
          ForEach(m.data.projects) { p in
            Button(p.name) { project = p.id }.buttonStyle(TaskButton(selected: project == p.id))
          }
          Button("Manage projects") { m.panel = .projects }
        }
      }
      HStack {
        HStack {
          Image(systemName: "magnifyingglass").foregroundStyle(Ocean.muted)
          TextField("Search tasks", text: $search)
          if !search.isEmpty {
            Button {
              search = ""
            } label: {
              Image(systemName: "xmark.circle.fill")
            }.buttonStyle(.plain)
          }
        }.taskField()
        Button {
          sorting.toggle()
        } label: {
          Label(order.rawValue, systemImage: "arrow.up.arrow.down")
        }
        .popover(isPresented: $sorting) {
          VStack(alignment: .leading) {
            ForEach(TaskOrder.allCases, id: \.self) { o in
              Button(o.rawValue) {
                order = o
                sorting = false
              }.buttonStyle(TaskButton(selected: order == o))
            }
          }.padding().background(Ocean.navy)
        }.help("Sort tasks")
        Button {
          recommending.toggle()
          skip = 0
        } label: {
          ViewThatFits {
            Label("What next?", systemImage: "sparkles")
            Image(systemName: "sparkles")
          }
        }.buttonStyle(TaskButton(selected: recommending)).help("What should I do next?")
      }
    }
  }
  var recommendation: some View {
    VStack(alignment:.leading){
    Stepper("Available time · \(available) min", value: $available, in: 5...240, step: 5)
    Intelligence(m:m,limit:available)
    }
  }
  @ViewBuilder var list: some View {
    let rows = m.data.visibleTasks(
      filter, query: search, order: order, project: project, now: m.now)
    if rows.isEmpty {
      VStack(spacing: 9) {
        Image(systemName: search.isEmpty ? "checklist" : "magnifyingglass").font(.largeTitle)
          .foregroundStyle(Ocean.accent)
        Text(m.data.tasks.isEmpty ? "Your first task starts here" : "No matching tasks").font(
          .title3)
        Text(
          m.data.tasks.isEmpty
            ? "Add a title, or use Quick Add to include a date and duration."
            : "Try a different search or filter."
        ).foregroundStyle(Ocean.muted)
      }.frame(maxWidth: .infinity).padding(.vertical, 40).taskSurface()
    }
    ForEach(TaskGroup.allCases, id: \.self) { group in
      let section = rows.filter { $0.group(m.now) == group }
      if !section.isEmpty {
        VStack(alignment: .leading, spacing: 9) {
          Button {
            if !collapsed.insert(group).inserted { collapsed.remove(group) }
          } label: {
            HStack {
              Image(systemName: collapsed.contains(group) ? "chevron.right" : "chevron.down").font(
                .caption)
              Text(group.rawValue).font(.headline)
              Text("\(section.count)").font(.caption).foregroundStyle(Ocean.accent)
            }
          }.buttonStyle(.plain)
          if !collapsed.contains(group) {
            ForEach(section) { t in
              TaskTile(m: m, t: t, toggle: { toggle(t) }, remove: { remove(t) })
                .draggable("task/" + t.id.uuidString)
                .dropDestination(for: String.self) { items, _ in
                  guard order == .manual, let id = items.first,
                    let source = section.first(where: { "task/" + $0.id.uuidString == id })
                  else { return false }
                  return m.data.tasks.moveTaskItem(source.id, onto: t.id)
                }
            }
          }
        }
      }
    }
  }
  func toggle(_ t: WorkTask) {
    withAnimation(reduced ? nil : .easeInOut(duration: 0.23)) {
      m.data.setDone(t.id, !t.done, at: Date())
    }
    notice = t.done ? "Task restored" : "✓  Task completed"
    undo = { [m] in m.data.setDone(t.id, t.done, at: Date()) }
  }
  func remove(_ t: WorkTask) {
    guard m.confirm("Delete this task, its sessions and linked routines?", "Delete"),
      let restore = m.data.removeForUndo(t.id, at: Date())
    else { return }
    notice = "Task deleted"
    undo = { [m] in restore(&m.data) }
  }
}

