import Foundation

enum AgentTool: String {
  case today, week, tomorrow, compare, insights, remember, center, temporary, history, next, small,
    slot, prior, brain, overwhelmed, project, fit
  static func parse(_ key: String) -> Self? {
    switch key {
    case "agent mode", "open agent mode", "plan my day around my classes",
      "what can i realistically accomplish today", "am i scheduling more work than i have time for",
      "simplify my schedule", "plan today":
      return .today
    case "organize my week", "plan my week", "help me catch up on overdue assignments",
      "prepare a realistic plan for my upcoming exam",
      "move my unfinished tasks into available time this week", "what should i move to tomorrow":
      return .week
    case "plan tomorrow": return .tomorrow
    case "compare two possible schedules", "compare scenarios": return .compare
    case "summarize my weekly productivity", "show my behavioral insights": return .insights
    case "what do you remember about me", "why did you remember that", "forget this information",
      "update my preferences", "memory center":
      return .center
    case "do not remember this conversation", "temporary mode": return .temporary
    case "stop using my focus history": return .history
    case "what should i work on next", "what should i do next", "which task should i prioritize":
      return .next
    case "what is the smallest actionable step i can take": return .small
    case "find 45 minutes for a focus session": return .slot
    case "what was i working on before i was interrupted",
      "show me what i left unfinished yesterday":
      return .prior
    case "second brain", "open second brain", "what do i know about this project",
      "find my notes related to a specific task", "show me unfinished ideas from last month":
      return .brain
    case "help me get started when i feel overwhelmed": return .overwhelmed
    case "which project needs my attention": return .project
    case "do i have enough time to complete this assignment": return .fit
    default:
      if key.hasPrefix("organize my week,") || key.hasPrefix("prepare a realistic plan for my ") {
        return .week
      }
      if key.hasPrefix("what happens if ") || key.hasPrefix("can i fit ")
        || key.hasPrefix("can i finish all my assignments")
      {
        return .compare
      }
      if key.hasPrefix("remember that ") || key.hasPrefix("i prefer ") { return .remember }
      if [
        "find everything related to ", "show me everything related to ", "where did i write about ",
        "what ideas have i saved about ", "find my notes related to ",
      ].contains(where: key.hasPrefix) {
        return .brain
      }
      return nil
    }
  }
}
struct ScheduleEdit {
  struct Change: Equatable { let date: Date?, blocks: [DateInterval]? }
  let before: [UUID: Change], after: [UUID: Change]
  init?(_ d: Memory, _ plan: Schedule, approved: Bool) {
    guard approved, !plan.slots.isEmpty else { return nil }
    let proposed = Set(plan.slots.map(\.task))
    let fixed = d.tasks.filter { !$0.done && !proposed.contains($0.id) }.flatMap { $0.blocks ?? [] }
    var last = Date.distantPast
    for slot in plan.slots {
      guard slot.time.start >= last, slot.time.duration > 0,
        !fixed.contains(where: { $0.start < slot.time.end && slot.time.start < $0.end })
      else { return nil }
      last = slot.time.end
    }
    var a = [UUID: Change]()
    var b = [UUID: Change]()
    for id in Set(plan.slots.map(\.task)) {
      guard let t = d.tasks.first(where: { $0.id == id && !$0.done && d.canPlan($0) }) else {
        return nil
      }
      let blocks = plan.blocks(id)
      a[id] = Change(date: t.planned, blocks: t.blocks)
      b[id] = Change(date: blocks.first?.start, blocks: blocks)
    }
    before = a
    after = b
  }
  func applying(_ d: Memory, reverse: Bool = false) -> Memory? {
    var copy = d
    let expected = reverse ? after : before
    for (id, value) in reverse ? before : after {
      guard let i = d.tasks.firstIndex(where: { $0.id == id && !$0.done && d.canPlan($0) }),
        expected[id] == Change(date: d.tasks[i].planned, blocks: d.tasks[i].blocks)
      else { return nil }
      copy.tasks[i].planned = value.date
      copy.tasks[i].blocks = value.blocks
    }
    return copy
  }
}
@MainActor extension Companion {
  func context(_ date: Date) -> CognitiveContext {
    var safe = data
    if safe.graph.scopes.contains(.calendar) && !ContextBridge.systemAllowed(.calendar) {
      safe.graph.scopes.remove(.calendar)
    }
    return CognitiveContext(safe, now: date, temporary: temporary)
  }
  func openAgent(_ scenario: Scenario = Scenario(), compare: Bool = false) {
    checkSources()
    scenarioSeed = scenario
    compareSeed = compare
    panel = .agent
  }
  func handleAgent(_ text: String) {
    let key = text.lowercased()
    guard let tool = AgentTool.parse(key) else { return }
    let ctx = context(Date())
    switch tool {
    case .temporary:
      temporary = true
      tell("Temporary conversation on. Explicit edits still save.")
    case .history:
      data.policy.useHistory = false
      data.preferences.personalize = false
      data.graph.scopes.remove(.sessions)
      tell(error.nonEmpty ?? "History learning and session mapping are off.")
    case .remember:
      guard !temporary else {
        tell("Temporary conversation is on. Nothing saved.")
        return
      }
      var fact = PersonalFact(text: text, source: "Assistant request")
      if key.contains("morning") { fact.kind = .morning }
      for (i, day) in Calendar.current.weekdaySymbols.enumerated()
      where key.contains("every " + day.lowercased()) {
        fact.weekday = i + 1
        fact.kind = .weekly
      }
      pendingFact = fact
      panel = .memoryCenter
      tell("Review the entry and confirm any times before saving.")
    case .center: panel = .memoryCenter
    case .brain:
      let prefixes = [
        "find everything related to ", "show me everything related to ", "where did i write about ",
        "what ideas have i saved about ", "find my notes related to ",
      ]
      openMap(key.contains("unfinished") ? "unfinished" : "library")
      if let prefix = prefixes.first(where: key.hasPrefix) {
        query = String(text.dropFirst(prefix.count))
      }
    case .overwhelmed: simplify()
    case .insights:
      panel = .access
      guard data.canLearn, !temporary else {
        tell("History is off. No behavioral summary generated.")
        return
      }
      let b = Behavior(data)
      let minutes = b.daily(0, ending: Date()).suffix(7).compactMap { $0 }
      let completed = b.daily(2, ending: Date()).suffix(7).compactMap { $0 }
      if minutes.isEmpty && completed.isEmpty {
        tell("No retained observations for the last seven days.")
      } else {
        tell(
          "Last seven days · " + String(Int(minutes.reduce(0, +))) + " recorded focus minutes and "
            + String(Int(completed.reduce(0, +))) + " recorded completions.")
      }
    case .slot:
      if let open = ctx.plan(Scenario(days: 7, exclude: Set(ctx.tasks.map(\.id)))).free.first(
        where: { $0.duration >= 2700 })
      {
        tell(
          "A 45-minute opening starts " + open.start.formatted()
            + ", before placing other tasks. Check imported commitments.")
      } else {
        tell("No 45-minute opening in the next seven days of this plan.")
      }
    case .prior:
      let yesterday = key.contains("yesterday")
      let t = ctx.tasks.filter { t in
        if yesterday {
          return [t.planned, t.saved?.timestamp].compactMap { $0 }.contains {
            Calendar.current.isDateInYesterday($0)
          }
        }
        return t.paused != nil || t.saved != nil || t.id == ctx.selected
      }.sorted { ($0.saved?.timestamp ?? .distantPast) > ($1.saved?.timestamp ?? .distantPast) }
      tell(
        t.isEmpty
          ? "No matching unfinished work in permitted tasks."
          : t.prefix(4).map { $0.title + ($0.saved?.next.nonEmpty.map { " · " + $0 } ?? "") }
            .joined(separator: " · "))
    case .fit:
      guard let t = ctx.tasks.first(where: { $0.id == ctx.selected }) else {
        tell("Choose a permitted assignment first.")
        return
      }
      let n = ctx.remaining(t)
      let free = ctx.openings(ctx.now, from: ctx.now).first
      let minutes = free?.start == ctx.now ? Int((free?.duration ?? 0) / 60) : 0
      tell(
        "\(minutes) minutes open now before placing other tasks. \(t.title) · \(n.minutes) min · \(n.source)."
      )
    case .next, .small, .project:
      guard
        let pick = ctx.immediate(tool == .small ? 5 : 240).first(where: {
          tool != .project || $0.task.project != nil
        })
      else {
        tell("No ready match in this opening. Review the schedule.")
        return
      }
      let title =
        tool == .project
        ? data.projects.first { $0.id == pick.task.project }?.name ?? pick.task.title
        : pick.task.title
      tell(title + " · " + pick.step + " · " + pick.reason)
    case .week, .today, .tomorrow, .compare:
      var s = Scenario(days: tool == .week || tool == .compare ? 7 : 1)
      if tool == .tomorrow { s.offset = 1 }
      if key.contains("two-hour") { s.pause = 120 }
      if key.contains("workout") { s.extra = 45 }
      if key.contains("another project") { s.extra = 60 }
      if key.contains("meeting") { s.delayed = 30 }
      if key.contains("twice") { s.multiplier = 2 }
      if key.contains("postpone") { s.deferID = ctx.selected }
      if key.contains("friday") {
        s.days = (6 - ctx.calendar.component(.weekday, from: ctx.now) + 7) % 7 + 1
      }
      openAgent(s, compare: tool == .compare)
      tell("Review the assumptions and proposed time blocks. No dates changed.")
    }
  }
}
