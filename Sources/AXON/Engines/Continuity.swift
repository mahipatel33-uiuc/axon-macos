import Foundation

enum ContextTimelineEngine {
  static func snapshot(_ d: Memory, now: Date = Date()) -> Moment? {
    guard let t = d.current, d.graph.allows(t.project) else { return nil }
    let s = t.saved
    let notes =
      d.graph.scopes.contains(.notes) && t.project != nil
      ? d.notes.filter { $0.project == t.project && d.graph.nodes[$0.id] != nil }.map(\.id) : []
    let resources = (s?.resources ?? []).filter {
      $0.app ? d.preferences.allowApps : d.preferences.allowFiles
    }
    return Moment(
      date: now, task: t.id, project: t.project, title: t.title,
      last: s?.last ?? t.steps.last(where: { $0.done })?.title ?? "",
      next: s?.next ?? t.steps.first(where: { !$0.done })?.title ?? "", notes: notes,
      resources: resources, remaining: d.active.map { Int(ceil($0.length - $0.worked(now))) })
  }
  static func compare(_ a: Moment, _ b: Moment) -> String {
    var differences = [String]()
    for (label, x, y) in [
      ("Task", a.title, b.title), ("Progress", a.last, b.last), ("Next", a.next, b.next),
      (
        "Remaining seconds", a.remaining.map(String.init) ?? "—",
        b.remaining.map(String.init) ?? "—"
      ),
    ] where x != y { differences.append(label + " · " + x + " → " + y) }
    if a.resources != b.resources { differences.append("Selected resources changed") }
    if a.notes != b.notes { differences.append("Associated notes changed") }
    return differences.isEmpty ? "No recorded differences." : differences.joined(separator: "\n")
  }
  static func interval(_ request: String, now: Date = Date()) -> DateInterval? {
    let c = Calendar.current
    if request.contains("today") { return c.dateInterval(of:.day,for:now) }
    if request.contains("last week") {
      return c.date(byAdding: .weekOfYear, value: -1, to: now).flatMap {
        c.dateInterval(of: .weekOfYear, for: $0)
      }
    }
    if request.contains("last friday") {
      return c.nextDate(
        after: now, matching: DateComponents(weekday: 6), matchingPolicy: .nextTime,
        direction: .backward
      ).flatMap { c.dateInterval(of: .day, for: $0) }
    }
    let offset = request.contains("yesterday") ? -1 : request.contains("two weeks ago") ? -14 : 0
    return offset == 0
      ? nil
      : c.date(byAdding: .day, value: offset, to: now).flatMap { c.dateInterval(of: .day, for: $0) }
  }
}
enum CognitiveFrictionEngine {
  static func suggestion(_ d: Memory) -> String? {
    guard d.preferences.personalize, d.graph.suggestions, d.active?.start == nil, let t = d.current,
      d.graph.allows(t.project), !d.graph.muted.contains(t.id)
    else { return nil }
    let allowed = Set(d.tasks.filter { $0.project == t.project }.map(\.id))
    let outcomes = d.graph.events.filter {
      allowed.contains($0.subject) && ["postpone", "start"].contains($0.event)
    }
    let recent = outcomes.filter { $0.subject == t.id }.suffix(5)
    let baseline = outcomes.filter { $0.subject != t.id }
    let n = recent.filter { $0.event == "postpone" }.count
    guard n >= 3, baseline.count >= 5,
      Double(n) / Double(recent.count) > Double(baseline.filter { $0.event == "postpone" }.count)
        / Double(baseline.count) + 0.2
    else { return nil }
    return
      "You deferred this task \(n) times in \(recent.count) choices, more often than your other tasks here. Try a five-minute start?"
  }
}
enum AttentionRecoveryEngine {
  static func task(_ d: Memory) -> WorkTask? {
    if let t = d.current { return d.graph.allows(t.project) ? t : nil }
    let candidates = d.tasks.filter {
      !$0.done && d.graph.allows($0.project) && ($0.saved != nil || $0.paused != nil)
    }
    return candidates.max {
      ($0.saved?.timestamp ?? .distantPast) < ($1.saved?.timestamp ?? .distantPast)
    }
  }
  static func strategy(_ d: Memory) -> String {
    guard d.preferences.personalize, let t = d.current else { return "Resume" }
    let ids = Set(d.tasks.filter { $0.project == t.project && $0.category == t.category }.map(\.id))
    let votes = d.graph.events.filter { ids.contains($0.subject) && $0.event == "shortHelpful" }
    let resumeVotes = d.graph.events.filter {
      ids.contains($0.subject) && $0.event == "resumeHelpful"
    }
    let net = votes.reduce(0.0) { $0 + $1.value }
    let other = resumeVotes.reduce(0.0) { $0 + $1.value }
    return votes.count >= 3 && net > max(0, other) ? "Five minutes" : "Resume"
  }
}
struct WorkspaceOffer {
  var id: UUID
  var title: String
  var reason: String
  var resources: [ApplicationReference]
  var signature: String {
    id.uuidString + "|" + resources.map(\.path).sorted().joined(separator: "|")
  }
}
enum PredictiveWorkspaceEngine {
  static func offer(_ d: Memory, now: Date = Date()) -> WorkspaceOffer? {
    guard let t = d.current, d.graph.allows(t.project) else { return nil }
    var candidates = [(WorkspaceOffer, Double)]()
    func add(_ id: UUID, _ refs: [ApplicationReference], _ why: String, _ weight: Double) {
      let authorized = refs.filter { $0.app ? d.preferences.allowApps : d.preferences.allowFiles }
      let offer = WorkspaceOffer(id: id, title: t.title, reason: why, resources: authorized)
      guard !authorized.isEmpty, !d.graph.avoided.contains(offer.signature) else { return }
      let votes = d.preferences.personalize ? d.graph.accepted[offer.signature] ?? 0 : 0
      candidates.append((offer, weight + Double(votes)))
    }
    if let saved = t.saved {
      add(t.id, saved.resources, "Selected in your checkpoint for this task", 4)
    }
    for r in d.routines where r.target == t.id {
      add(r.id, r.resources, "Saved routine · " + r.name, 3)
    }
    if d.preferences.personalize {
      for s in d.graph.moments where s.task == t.id || (s.project != nil && s.project == t.project)
      {
        let hour = Calendar.current.component(.hour, from: s.date)
        let bonus = d.graph.clockPreference && hour == Calendar.current.component(.hour, from: now)
        add(
          s.id, s.resources,
          "Recorded in " + s.title + " · " + s.date.formatted() + (bonus ? " · Same hour" : ""),
          2 + exp2(-max(0, now.timeIntervalSince(s.date)) / 604800) + (bonus ? 1 : 0))
      }
    }
    return candidates.max { $0.1 < $1.1 }?.0
  }
}
