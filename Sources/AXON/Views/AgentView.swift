import SwiftUI

struct AgentView: View {
  @ObservedObject var m: Companion
  @State var scenario: Scenario
  @State var compare: Bool
  @State var result: Schedule?
  @State var baseline: Schedule?
  @State var stamp = Date()
  @State var version = -1
  @State var progress = ""
  @State var run: Task<Void, Never>?
  @State var token = UUID()
  @State var message = ""

  var body: some View {
    SheetFrame(title: "Agent Mode", m: m) {
      Text("Local schedule preview · " + TimeZone.current.identifier).foregroundStyle(Ocean.foam)
      Text(
        "Plans start at least one minute from now. Only imported calendar intervals and confirmed weekly commitments are known. Refresh Calendar in Sources after changes. Approval updates planned dates and blocks in AXON only."
      ).font(.caption)
      TaskFlow {
        ForEach([1, 7], id: \.self) { n in
          Button(n == 1 ? "Day" : "Seven days") {
            scenario.days = n
            scenario.offset = 0
          }.buttonStyle(TaskButton(selected: scenario.days == n && scenario.offset == 0))
        }
        Button("Tomorrow") {
          scenario.days = 1
          scenario.offset = 1
        }.buttonStyle(TaskButton(selected: scenario.offset == 1))
        Button("Compare scenarios") { compare.toggle() }.buttonStyle(TaskButton(selected: compare))
        Button("Sources") { m.panel = .access }
      }
      DisclosureGroup("Edit suggestions and assumptions") {
        VStack(alignment: .leading, spacing: 10) {
          Stepper("Horizon · \(scenario.days) days", value: $scenario.days, in: 1...7)
          Stepper(
            "Break from now · \(scenario.pause) min", value: $scenario.pause, in: 0...480, step: 15)
          Stepper(
            "Reserve extra work now · \(scenario.extra) min", value: $scenario.extra, in: 0...480,
            step: 15)
          Stepper(
            "First commitment runs late · \(scenario.delayed) min", value: $scenario.delayed,
            in: 0...180, step: 5)
          Stepper(
            "Time estimate multiplier · \(scenario.multiplier)×", value: $scenario.multiplier,
            in: 1...3)
          Picker("Defer until tomorrow", selection: $scenario.deferID) {
            Text("None").tag(UUID?.none)
            ForEach(m.context(m.now).tasks) { t in Text(t.title).tag(Optional(t.id)) }
          }
          Text("Include in recalculation").font(.headline)
          ForEach(m.context(m.now).tasks) { t in
            Toggle(
              t.title,
              isOn: Binding(
                get: { !scenario.exclude.contains(t.id) },
                set: { on in
                  if on { scenario.exclude.remove(t.id) } else { scenario.exclude.insert(t.id) }
                }))
            if !scenario.exclude.contains(t.id) {
              if let date = scenario.notBefore[t.id] {
                HStack {
                  DatePicker(
                    "Earliest start",
                    selection: Binding(get: { date }, set: { scenario.notBefore[t.id] = $0 }))
                  Button("Clear") { scenario.notBefore[t.id] = nil }
                }
              } else {
                Button("Set earliest start for " + String(t.title.prefix(26))) {
                  scenario.notBefore[t.id] = Date().addingTimeInterval(3600)
                }
              }
            }
          }
          PlanningControls(m: m)
        }.padding(8)
      }
      HStack {
        Button("Calculate plan") { calculate() }.buttonStyle(TaskButton(selected: true))
        Button("Cancel") {
          cancel()
          m.panel = nil
        }
        if let edit = m.undoSchedule {
          Button("Undo changes") {
            cancel()
            message =
              m.applySchedule(edit, reverse: true)
              ? "Prior task dates restored." : "Task dates changed or unavailable. Undo stopped."
          }
        }
      }
      if !message.isEmpty { Text(message).foregroundStyle(Ocean.foam) }
      if run != nil { ProgressView(progress) }
      if let plan = result, version == m.revision {
        let ctx = m.context(stamp)
        DisclosureGroup("Fixed intervals · \(ctx.busy.count) imported events") {
          ForEach(0..<scenario.days, id: \.self) { i in
            let day = Calendar.current.date(byAdding: .day, value: i + scenario.offset, to: stamp)!
            ForEach(Array(ctx.commitments(day, late: scenario.delayed).enumerated()), id: \.offset)
            { pair in Text(pair.element.label + " · " + range(pair.element.interval)) }
          }
        }

        Text("✓ Reviewed permitted tasks and fixed intervals   ✓ Checked deadlines and capacity")
          .font(.caption)
        if compare, let base = baseline { summary(base, "A · Original assumptions") }
        summary(plan, compare ? "B · Adjusted assumptions" : "Suggested plan")
        Text(
          "Break \(scenario.pause) min · extra \(scenario.extra) min · first interval extension \(scenario.delayed) min · estimates \(scenario.multiplier)×"
        ).font(.caption)
        Text("Current → Suggested").font(.title3)
        ForEach(ctx.tasks) { t in
          let blocks = plan.blocks(t.id)
          VStack(alignment: .leading, spacing: 5) {
            Text(t.title).font(.headline)
            if let due = t.deadline {
              Text("Due " + due.formatted(date: .abbreviated, time: .omitted))
            }
            Text(
              t.blocks?.map { range($0) }.joined(separator: ", ").nonEmpty ?? t.planned?.formatted(
                date: .abbreviated, time: .omitted) ?? "Unscheduled"
            ).foregroundStyle(Ocean.muted)
            if blocks.isEmpty {
              Text("No change")
            } else {
              Text("→ " + blocks.map { range($0) }.joined(separator: ", ")).foregroundStyle(
                Ocean.accent)
              Text(ctx.remaining(t).source + " · priority \(t.priority ?? 0)").font(.caption)
              if let first = blocks.first {
                let reasons = CognitiveEngine.rank(
                  ctx, at: first.start, window: 240,
                  done: ctx.completed.union(
                    plan.slots.filter { $0.time.end <= first.start }.map(\.task)))
                if let reason = reasons.first(where: { $0.id == t.id }) {
                  Text(reason.reason).font(.caption)
                }
              }
            }
          }.frame(maxWidth: .infinity, alignment: .leading).padding(12).taskSurface()
        }
        Text(
          "Approval replaces the listed tasks’ previous time blocks. Unplaced portions need more time. Deadlines stay fixed."
        ).font(.caption)
        TaskFlow {
          Button("Approve changes") { approve(plan) }.buttonStyle(TaskButton(selected: true))
            .disabled(plan.slots.isEmpty)
          Button("Reject changes") {
            cancel()
            message = "Proposal discarded."
          }
          if compare {
            Button("Use option A") {
              scenario = Scenario(days: scenario.days, offset: scenario.offset)
              compare = false
            }
          }
        }
      } else if result != nil {
        Text("Context changed. Recalculate before approving.")
      }
    }.onAppear { calculate() }.onDisappear { cancel() }.onChange(of: scenario) { calculate() }
      .onChange(of: compare) { calculate() }
  }
  func range(_ b: DateInterval) -> String {
    b.start.formatted(.dateTime.weekday().month().day().hour().minute()) + "–"
      + b.end.formatted(date: .omitted, time: .shortened)
  }
  func summary(_ plan: Schedule, _ title: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title).font(.headline)
      Text(
        "\(plan.capacity) min free before tasks · \(plan.longest) min longest opening · \(plan.left) min left unplaced · \(plan.buffer) min buffer"
      )
      ForEach(Array(Set(plan.warnings)).sorted(), id: \.self) {
        Text($0).foregroundStyle(Ocean.foam)
      }
      DisclosureGroup("Work by day and available blocks") {
        ForEach(plan.free, id: \.start) { gap in
          let mins = plan.slots.filter { $0.time.start >= gap.start && $0.time.end <= gap.end }
            .reduce(0) { $0 + Int($1.time.duration / 60) }
          Text(range(gap) + " · \(mins) min placed")
        }
      }
    }.padding(14).taskSurface()
  }
  func cancel() {
    token = UUID()
    run?.cancel()
    run = nil
    result = nil
    baseline = nil
  }
  func calculate() {
    cancel()
    message = ""
    m.checkSources()
    let id = token
    let s = scenario
    let compareNow = compare
    stamp = Date().addingTimeInterval(60)
    version = m.revision
    let ctx = m.context(stamp)
    progress = "Checking commitments and deadlines…"
    run = Task { @MainActor in
      let work = Task.detached(priority: .userInitiated) {
        (ctx.plan(s), compareNow ? ctx.plan(Scenario(days: s.days, offset: s.offset)) : nil)
      }
      let pair = await withTaskCancellationHandler(
        operation: { await work.value }, onCancel: { work.cancel() })
      guard !Task.isCancelled, id == token else { return }
      result = pair.0
      baseline = pair.1
      run = nil
    }
  }
  func approve(_ plan: Schedule) {
    m.checkSources()
    guard version == m.revision, plan == result,
      (plan.slots.first?.time.start ?? .distantPast) > Date(),
      m.context(stamp).plan(scenario) == plan
    else {
      cancel()
      message = "Preview out of date. Please recalculate."
      return
    }
    guard let edit = ScheduleEdit(m.data, plan, approved: true) else {
      message =
        "Unchanged blocks conflict with this proposal. Review existing times before applying."
      return
    }
    cancel()
    message =
      m.applySchedule(edit)
      ? "Verified and saved \(edit.after.count) task schedules."
      : m.error.nonEmpty ?? "No edits applied."
  }
}
