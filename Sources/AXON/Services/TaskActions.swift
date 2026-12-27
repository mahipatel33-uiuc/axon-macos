import Foundation

@MainActor extension Companion {
  func focusOn(_ t: WorkTask, minutes: Int? = nil) {
    guard data.tasks.contains(where: { $0.id == t.id && !$0.done }) else { return }
    selectTask(t.id)
    if data.active != nil {
      if !isRunning { resume() }
    } else {
      start(min(240, max(1, minutes ?? t.estimate ?? data.preferences.minutes)))
    }
  }
  func saveBoardTask(_ draft: WorkTask) {
    var t = draft
    var d = data
    if let previous = d.tasks.first(where: { $0.id == t.id }) {
      t.activeSeconds = previous.activeSeconds
      t.paused = previous.paused
      if let old = previous.planned, let new = t.planned,
        Calendar.current.startOfDay(for: new) > old, d.preferences.personalize,
        d.preferences.retention > 0, d.graph.allows(t.project)
      {
        d.graph.events.append(Observation(subject: t.id, event: "postpone"))
      }
    }
    d.saveTask(t, at: Date())
    data = d
  }
}

enum TaskBreakdown {
  @MainActor static func generate(_ title: String) async throws -> [TaskStep] {
    let reply = try await LocalAnswers.shared.answer(
      "Suggest three small concrete steps for this task. Output only one short action per line, without headings or numbering. Task: "
        + title, spoken: false)
    try Task.checkCancellation()
    guard reply != "SEARCH_NEEDED" else { return [] }
    return Array(
      reply.components(separatedBy: .newlines).compactMap { line -> TaskStep? in
        let text = line.trim.replacingOccurrences(
          of: #"^(?:[-*•]|\d+[.)])\s+"#, with: "", options: .regularExpression
        ).trim
        return text.isEmpty ? nil : TaskStep(title: text)
      }.prefix(5))
  }
}

@MainActor extension Companion {
 func beginSuggested(_ pick:Recommendation){
 let ctx=context(Date())
 guard let fresh=ctx.immediate(pick.minutes).first(where:{$0.id==pick.id}),!isRunning else{notify("Availability changed. Review the next opening.");return}
 if let session=data.active?.task==pick.id ? data.active:pick.task.paused,session.length-session.elapsed>Double(fresh.minutes*60){
 guard confirm("Replace this task’s longer paused timer with the suggested session? Recorded time will be kept.","Start shorter session") else{return}
 selectTask(pick.id);data.finish(Date(),completed:false)
 }
 focusOn(fresh.task,minutes:fresh.minutes)
 if isRunning && data.selected==pick.id && !temporary{data.feedback(pick.id,accepted:true)}
 }
}
