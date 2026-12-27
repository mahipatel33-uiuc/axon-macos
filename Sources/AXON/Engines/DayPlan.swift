import Foundation

struct DayPlan {
  static func summary(_ data:Memory, key:String, now:Date) -> String {
    let cal = Calendar.current
    let date = cal.date(byAdding:.day,value:key == "tomorrow" ? 1 : 0,to:now) ?? now
    let imports = data.graph.visible(data.current?.project,all:true).filter {
      [.calendar,.reminders].contains($0.scope) && ($0.scheduled ?? .distantPast) >= now
    }.sorted { ($0.scheduled ?? .distantFuture) < ($1.scheduled ?? .distantFuture) }
    if key == "meeting" {
      guard let item = imports.first(where:{$0.scope == .calendar}), let at = item.scheduled else {
        return "No upcoming imported calendar event. Refresh Calendar in Sources."
      }
      return "Calendar · \(item.title) · \(at.formatted()). What decision or question should you bring?"
    }
    let today = imports.filter { $0.scheduled.map { cal.isDate($0,inSameDayAs:date) } == true }
    var entries = today.map { ($0.scheduled!, $0.scope.rawValue+" · "+$0.title) }
    entries += data.reminders.filter { $0.due >= now && cal.isDate($0.due,inSameDayAs:date) }
      .map { ($0.due,"AXON reminder · "+$0.title) }
    entries.sort { $0.0 < $1.0 }
    let available = today.first(where:{$0.scope == .calendar})?.scheduled.map { Int($0.timeIntervalSince(max(now,cal.startOfDay(for:date)))/60) }
    let tasks = data.visibleTasks(.today,query:"",order:.manual,project:nil,now:date).filter { data.graph.allows($0.project) }.sorted {
      if ($0.priority ?? 0) != ($1.priority ?? 0) { return ($0.priority ?? 0) > ($1.priority ?? 0) }
      if let available {
        let a = ($0.estimate ?? Int.max) <= available
        let b = ($1.estimate ?? Int.max) <= available
        if a != b { return a }
      }
      return ($0.planned ?? .distantFuture) < ($1.planned ?? .distantFuture)
    }
    var rows = entries.prefix(3).map { $0.0.formatted(date:.omitted,time:.shortened)+" "+$0.1 }
    rows += tasks.prefix(3).map { task in
      let minutes = task.estimate ?? (task.id == data.selected ? BehavioralPreference.typical(data)?.minutes : nil)
      return "AXON task · "+task.title+(minutes.map { " (~\($0) min)" } ?? "")
    }
    return (key == "tomorrow" ? "Tomorrow" : "Today") + " · " + (rows.isEmpty ? "No upcoming items found in saved plans." : rows.joined(separator:" · "))
  }
}
