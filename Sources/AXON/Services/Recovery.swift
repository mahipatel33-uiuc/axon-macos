import Foundation

@MainActor extension Companion {
  func observe(_ event: String, value: Double = 1) {
    guard !temporary, data.preferences.personalize, data.preferences.retention > 0, let t = current,
      data.graph.allows(t.project)
    else { return }
    data.graph.events.append(
      Observation(subject: t.id, event: event, value: value, session: data.active?.id))
  }
  func capture(_ manual: Bool = false) {
    guard manual || (data.graph.recordTimeline && data.preferences.retention > 0),
      var s = ContextTimelineEngine.snapshot(data)
    else {
      if manual { tell("Choose a nonprivate task first.") }
      return
    }
    s.bookmark = manual
    data.graph.moments.insert(s, at: 0)
    if manual { tell("Bookmarked this context.") }
  }
  func selectTask(_ id: UUID) {
    if data.selected != id && isRunning { capture() }
    data.select(id, at: Date())
    selectedAt = Date()
    recoveryAt = nil
    observe("choose")
    panel = nil
    feedback = ""
    suggestion = CognitiveFrictionEngine.suggestion(data)
    if suggestion == nil && !data.graph.muted.contains(id) && data.graph.suggestions && !isRunning,
      let offer = PredictiveWorkspaceEngine.offer(data)
    {
      suggestion = offer.reason + " · Preview workspace?"
    }
  }
  func recover() {
    guard current == nil || data.graph.allows(current?.project) else {
      tell("This project is private. Use Resume to return directly.")
      return
    }
    guard let t = AttentionRecoveryEngine.task(data) else {
      tell("Choose a task to refocus.")
      panel = .tasks
      return
    }
    if data.selected != t.id { selectTask(t.id) }
    show(false)
    simple = false
    recoveryAt = Date()
    suggestion = nil
    observe("recovery")
  }
  func resumeRecovery() {
    guard let date = recoveryAt else { return }
    let short =
      !isRunning && (AttentionRecoveryEngine.strategy(data) == "Five minutes" || data.active == nil)
    if !isRunning { if short { start(5) } else { resume() } }
    if isRunning {
      observe("resumed", value: Date().timeIntervalSince(date))
      recoveryAt = nil
      strategyFeedback = short ? "shortHelpful" : "resumeHelpful"
    }
  }
  func preview(_ offer: WorkspaceOffer?) {
    guard let offer else {
      tell("No saved workspace available for this task.")
      return
    }
    workspace = offer
    previewResources = offer.resources
    previewAt = Date()
    panel = .preview
  }
  func contextCommand(_ key: String) {
    switch key {
    case "hello": tell("I’m here. What would you like to do?")
    case let capture where capture.hasPrefix("captureTask "):
      edit(WorkTask.parse(String(capture.dropFirst(12)),now:Date()))
      tell("Review your task, then save it.")
    case "nextTask":
      let tasks = context(Date()).immediate(240)
      guard let pick = tasks.first(where:{$0.task.id != data.selected}) ?? tasks.first else {
        tell("No open tasks outside private projects."); return
      }
      guard confirm("Start focus on " + pick.task.title + "?\n" + pick.reason,"Start focus") else { tell("Focus unchanged."); return }
      beginSuggested(pick)
      tell(data.selected==pick.id && isRunning ? "Focusing on " + pick.task.title:"Focus unchanged.")
    case "moveTask":
      guard var t = current, data.graph.allows(t.project) else { tell("Choose a nonprivate task first."); return }
      guard confirm("Plan " + t.title + " for tomorrow and keep its deadline?", "Move") else { tell("Plan unchanged."); return }
      t.planned = Calendar.current.date(byAdding:.day,value:1,to:Date())
      saveBoardTask(t); tell(error.nonEmpty ?? "Planned for tomorrow.")
    case "taskSteps":
      guard let t = current, data.graph.allows(t.project) else { tell("Choose a nonprivate task first."); return }
      edit(t); suggestSteps = true
      tell("Review the suggested subtasks before saving.")
    case "clock": tell("It’s " + Date().formatted(date:.omitted,time:.shortened) + ".")
    case "timer":
      guard let focus = data.active else { tell("There’s no active focus timer."); return }
      let remaining = max(0,Int(ceil(focus.length - focus.worked(Date()))))
      tell((isRunning ? "" : "Paused. ") + "\(remaining / 60) minutes and \(remaining % 60) seconds left.")
    case "recap": tell(recap)
    case "plan", "tomorrow", "meeting":
      checkSources()
      tell(DayPlan.summary(data,key:key,now:Date()))
    case "estimate":
      if let t = BehavioralPreference.typical(data) { tell("Median of \(t.count) similar completed sessions · \(t.minutes) minutes.") }
      else { tell("I need at least three similar completed sessions with learning enabled.") }
    case "friction":
      tell(CognitiveFrictionEngine.suggestion(data) ?? "No clear pattern in the available history. Try one step for five minutes.")
    case "recover":
      recover()
      if recoveryAt != nil { tell(recap) }
    case "snapshot": capture(true)
    case "workspace": preview(PredictiveWorkspaceEngine.offer(data))
    case "postpone":
      guard current != nil, !isRunning else {
        tell("Choose a task and pause before deferring it.")
        return
      }
      observe("postpone")
      if let i = data.tasks.firstIndex(where: { $0.id == data.selected }) {
        data.tasks[i].blocks=nil
        data.tasks[i].planned = Calendar.current.date(byAdding: .day, value: 1, to: Date())
      }
      tell("Planned for tomorrow.")
      suggestion = CognitiveFrictionEngine.suggestion(data)
    default:
      mapRequest = key
      panel = .timeline
    }
  }
}
