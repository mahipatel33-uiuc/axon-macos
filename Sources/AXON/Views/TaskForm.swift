import SwiftUI

struct TaskForm: View {
  @ObservedObject var m: Companion
  let close: () -> Void, saved: () -> Void
  @FocusState private var titleFocus: Bool
  @State private var showDetails = false
  @State private var showDuration = false
  @State private var duration = ""
  @State private var showProjects = false
  @State private var project = ""
  @State private var managing = false
  @State private var category = ""
  @State private var original = ""
  @State private var step = ""
  @State private var submitted = false
  @State private var issue = ""
  @State private var suggestions = [TaskStep]()
  @State private var generation: Task<Void, Never>?
  @State private var aiIssue = ""
  var existing: Bool { m.data.tasks.contains { $0.id == m.draft.id } }
  var categories: [String] {
    var names = WorkTask.categories
    for n in (m.data.categories ?? []) + m.data.tasks.map(\.category) + [m.draft.category]
    where !n.isEmpty && !names.contains(n) { names.append(n) }
    return names
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text(existing ? "Task details" : "Add Task").font(.title2.weight(.semibold))
        Spacer()
        Button("Cancel", action: close).keyboardShortcut(.cancelAction)
      }.padding(18).background(alignment: .trailing) { Surf().frame(width: 210) }
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          TextField("What do you need to get done?", text: $m.draft.title, axis: .vertical)
            .font(.system(size: 17, weight: .medium)).lineLimit(1...5).taskField().focused(
              $titleFocus
            )
            .overlay(
              RoundedRectangle(cornerRadius: 11).strokeBorder(titleFocus ? Ocean.accent : .clear))
          Button {
            showDetails.toggle()
          } label: {
            Label(
              showDetails ? "Hide description" : "Description",
              systemImage: showDetails ? "chevron.up" : "text.alignleft")
          }.buttonStyle(TaskButton(quiet: true))
          if showDetails {
            TextField(
              "Add details",
              text: Binding(get: { m.draft.details ?? "" }, set: { m.draft.details = $0 }),
              axis: .vertical
            )
            .lineLimit(3...10).taskField()
          }
          categoryArea
          projects
          dates
          options
          DependencyEditor(m:m)
          steps
          if existing {
            if let checkpoint = m.draft.saved {
              Text(
                "Saved \(checkpoint.timestamp.formatted()) · \(checkpoint.last) → \(checkpoint.next)"
              ).foregroundStyle(Ocean.muted)
            }
            let seconds = Int(m.data.worked(m.draft, at: Date()))
            if seconds > 0 { Label("\(seconds/60)m \(seconds%60)s recorded", systemImage: "timer") }
            if !m.draft.done {
              Button("Choose for Current Focus") { save(choose: true) }
            }
          }
        }.padding(.horizontal, 18).padding(.bottom, 12)
      }
      VStack(spacing: 7) {
        if m.draft.title.trim.isEmpty {
          Text("Enter a title to save").font(.caption).foregroundStyle(Ocean.muted)
        }
        if !issue.isEmpty { Text(issue).foregroundStyle(Ocean.foam).font(.caption) }
        Button {
          save()
        } label: {
          Label("Save Task", systemImage: "checkmark").font(.headline).padding(.vertical, 5).frame(
            maxWidth: .infinity)
        }.buttonStyle(TaskButton(selected: true)).keyboardShortcut("s", modifiers: .command)
          .disabled(submitted || m.draft.title.trim.isEmpty || m.locked)
      }.padding(16).background(Ocean.marine)
    }.onAppear {
      titleFocus = !existing
      showDetails = m.draft.details?.isEmpty == false
      if let n = m.draft.estimate, ![5, 15, 25, 45, 60].contains(n) {
        duration = String(n)
        showDuration = true
      }
      if m.suggestSteps {
        m.suggestSteps = false
        suggest()
      }
    }.onDisappear { generation?.cancel() }
  }
  func heading(_ text: String) -> some View {
    Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ocean.foam)
  }
  var categoryArea: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        heading("Category")
        Spacer()
        Button(managing ? "Done" : "Manage") { managing.toggle() }.buttonStyle(
          TaskButton(quiet: true))
      }
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 79), spacing: 6)], spacing: 6) {
        ForEach(categories, id: \.self) { name in
          Button {
            m.draft.category = m.draft.category == name ? "" : name
          } label: {
            VStack(spacing: 5) {
              Image(systemName: WorkTask.icon(name)).font(.system(size: 17))
              Text(name).lineLimit(1).minimumScaleFactor(0.76)
            }.frame(maxWidth: .infinity)
          }.buttonStyle(TaskButton(selected: m.draft.category == name)).help(name)
        }
      }
      if managing {
        ForEach(categories.filter { !WorkTask.categories.contains($0) }, id: \.self) { n in
          HStack {
            Text(n)
            Spacer()
            Button("Rename") {
              original = n
              category = n
            }
            Button("Remove") {
              if m.confirm("Remove this category from all tasks?", "Remove") {
                updateCategory(n, "")
              }
            }
          }
        }
        HStack {
          TextField("Category name", text: $category).taskField()
          Button(original.isEmpty ? "Create" : "Rename") { updateCategory(original, category.trim) }
            .disabled(
              category.trim.isEmpty
                || categories.contains {
                  $0.localizedCaseInsensitiveCompare(category.trim) == .orderedSame
                })
        }
      }
    }
  }
  func updateCategory(_ old: String, _ name: String) {
    var d = m.data
    var custom = categories.filter { !WorkTask.categories.contains($0) && $0 != old }
    if !name.isEmpty { custom.append(name) }
    d.categories = custom
    if !old.isEmpty {
      for i in d.tasks.indices where d.tasks[i].category == old { d.tasks[i].category = name }
    }
    if old.isEmpty || m.draft.category == old { m.draft.category = name }
    m.data = d
    original = ""
    category = ""
  }
  var projects: some View {
    VStack(alignment: .leading, spacing: 8) {
      heading("Project")
      Button {
        showProjects.toggle()
      } label: {
        HStack {
          Image(systemName: "folder")
          Text(m.data.projects.first(where: { $0.id == m.draft.project })?.name ?? "Unassigned")
          Spacer()
          Image(systemName: "chevron.down")
        }.padding(.vertical, 3)
      }
      if showProjects {
        TaskFlow {
          Button("Unassigned") {
            m.draft.project = nil
            showProjects = false
          }
          ForEach(m.data.projects) { p in
            Button(p.name) {
              m.draft.project = p.id
              showProjects = false
            }.buttonStyle(TaskButton(selected: p.id == m.draft.project))
          }
        }
        HStack {
          TextField("New project", text: $project).taskField()
          Button("Create") {
            let p = Project(name: project.trim)
            m.data.projects.append(p)
            m.draft.project = p.id
            project = ""
            showProjects = false
          }.disabled(
            project.trim.isEmpty
              || m.data.projects.contains {
                $0.name.localizedCaseInsensitiveCompare(project.trim) == .orderedSame
              })
        }
      }
    }
  }
  var dates: some View {
    let c = Calendar.current
    let today = Date()
    let tomorrow = c.date(byAdding: .day, value: 1, to: Date())!
    let end = WorkTask.endOfWeek(today)
    let planned = m.draft.planned
    return VStack(alignment: .leading, spacing: 9) {
      heading(
        "Planned date"
          + (planned.map { "  ·  " + $0.formatted(date: .abbreviated, time: .omitted) } ?? ""))
      TaskFlow {
        dateButton("Today", today)
        dateButton("Tomorrow", tomorrow)
        Button("This Week") { m.draft.planned = end }.help("Last day of this calendar week")
          .buttonStyle(
            TaskButton(
              selected: planned == end && !c.isDateInToday(end) && !c.isDateInTomorrow(end)))
        TaskCalendar(
          label: "Pick a Date", value: $m.draft.planned,
          highlighted: planned.map { !c.isDateInToday($0) && !c.isDateInTomorrow($0) && $0 != end }
            ?? false)
        Button("No Date") { m.draft.planned = nil }.buttonStyle(
          TaskButton(selected: planned == nil))
      }
      HStack {
        TaskCalendar(
          label: m.draft.deadline.map { "Due " + $0.formatted(date: .abbreviated, time: .omitted) }
            ?? "Add deadline", value: $m.draft.deadline)
        if m.draft.deadline != nil { Button("Clear") { m.draft.deadline = nil } }
      }
      if let p = planned, let due = m.draft.deadline, c.startOfDay(for: p) > due {
        Text("Planned after the deadline").font(.caption).foregroundStyle(Ocean.foam)
      }
    }
  }
  func dateButton(_ text: String, _ d: Date) -> some View {
    Button(text) { m.draft.planned = d }.buttonStyle(
      TaskButton(
        selected: m.draft.planned.map { Calendar.current.isDate($0, inSameDayAs: d) } ?? false))
  }
  var options: some View {
    VStack(alignment: .leading, spacing: 10) {
      heading("Priority")
      TaskFlow {
        ForEach(-1...1, id: \.self) { i in
          Button {
            m.draft.priority = m.draft.priority == i ? nil : i
          } label: {
            Label(
              ["Low", "Normal", "High"][i + 1],
              systemImage: ["arrow.down", "minus", "arrow.up"][i + 1])
          }.buttonStyle(TaskButton(selected: m.draft.priority == i, pill: true))
        }
      }
      heading("Estimated duration").padding(.top, 7)
      TaskFlow {
        ForEach([5, 15, 25, 45, 60], id: \.self) { n in
          Button("\(n) min") {
            m.draft.estimate = !showDuration && m.draft.estimate == n ? nil : n
            showDuration = false
          }
          .buttonStyle(TaskButton(selected: !showDuration && m.draft.estimate == n))
        }
        Button("Custom") {
          showDuration.toggle()
          m.draft.estimate = nil
        }.buttonStyle(TaskButton(selected: showDuration))
      }
      if showDuration { TextField("Minutes · 1–1440", text: $duration).taskField() }
      heading("Difficulty").padding(.top, 7)
      TaskFlow {
        ForEach(WorkTask.difficulties.indices, id: \.self) { i in
          let name = WorkTask.difficulties[i]
          Button {
            m.draft.difficulty = m.draft.difficulty == name ? "" : name
          } label: {
            HStack(spacing: 5) {
              HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<3) { j in
                  Capsule().frame(width: 3, height: CGFloat(5 + 4 * j)).opacity(j <= i ? 1 : 0.24)
                }
              }
              Text(name)
            }
          }.buttonStyle(TaskButton(selected: m.draft.difficulty == name))
        }
      }
      if !m.draft.difficulty.isEmpty && !WorkTask.difficulties.contains(m.draft.difficulty) {
        Button(m.draft.difficulty + " ×") { m.draft.difficulty = "" }
      }
    }
  }
  var steps: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        heading("Subtasks")
        Spacer()
        Button {
          suggest()
        } label: {
          Label(generation == nil ? "Break It Down" : "Thinking…", systemImage: "sparkles")
        }
        .disabled(generation != nil || m.draft.title.trim.isEmpty).help(
          "Suggest steps with the local model")
      }
      if !m.draft.steps.isEmpty {
        let count = m.draft.steps.filter(\.done).count
        ProgressView(value: Double(count), total: Double(m.draft.steps.count))
        Text("\(count) of \(m.draft.steps.count) complete").font(.caption)
      }
      ForEach($m.draft.steps) { $s in
        HStack {
          Image(systemName: "line.3.horizontal").draggable("step/" + s.id.uuidString).help(
            "Drag to reorder")
          TaskCheck(done: s.done) { s.done.toggle() }
          TextField("Step", text: $s.title, axis: .vertical).taskField()
          Button {
            let id = s.id
            m.draft.steps.removeAll { $0.id == id }
          } label: {
            Image(systemName: "xmark")
          }.accessibilityLabel("Remove step")
        }.dropDestination(for: String.self) { items, _ in
          guard
            let source = m.draft.steps.first(where: { "step/" + $0.id.uuidString == items.first })
          else { return false }
          return m.draft.steps.moveTaskItem(source.id, onto: s.id)
        }
      }
      HStack {
        TextField("One small step", text: $step).taskField().onSubmit { add() }
        Button("Add Step") { add() }.disabled(step.trim.isEmpty)
      }
      if !aiIssue.isEmpty { Text(aiIssue).font(.caption) }
      if !suggestions.isEmpty { heading("Suggestions · only accepted steps are saved") }
      ForEach($suggestions) { $s in
        HStack {
          TextField("Suggestion", text: $s.title, axis: .vertical).taskField()
          Button("Accept") {
            m.draft.steps.append(s)
            let id = s.id
            suggestions.removeAll { $0.id == id }
          }.disabled(s.title.trim.isEmpty)
          Button("Skip") {
            let id = s.id
            suggestions.removeAll { $0.id == id }
          }
        }
      }
    }
  }
  func suggest() {
    let title = m.draft.title.trim
    aiIssue = ""
    suggestions = []
    generation = Task { @MainActor in
      defer { generation = nil }
      do {
        let generated = try await TaskBreakdown.generate(title)
        guard title == m.draft.title.trim else {
          aiIssue = "The title changed. Try again."
          return
        }
        suggestions = generated
        if suggestions.isEmpty { aiIssue = "No suggestions returned. Add your own steps." }
      } catch { if !Task.isCancelled { aiIssue = "Local AI unavailable. Add steps manually." } }
    }
  }
  func add() {
    guard !step.trim.isEmpty else { return }
    m.draft.steps.append(TaskStep(title: step.trim))
    step = ""
  }
  func save(choose: Bool = false) {
    guard !submitted, !m.locked, !m.draft.title.trim.isEmpty else { return }
    if showDuration {
      guard let n = Int(duration.trim), (1...1440).contains(n) else {
        issue = "Enter 1–1440 minutes."
        return
      }
      m.draft.estimate = n
    }
    guard !m.draft.steps.contains(where: { $0.title.trim.isEmpty }) else {
      issue = "Fill in or remove empty steps."
      return
    }
    submitted = true
    add()
    m.draft.title = m.draft.title.trim
    let id = m.draft.id
    m.saveBoardTask(m.draft)
    guard m.error.isEmpty else {
      issue = m.error
      submitted = false
      return
    }
    if choose { m.selectTask(id) } else { saved() }
  }
}
