import Foundation

extension Memory {
  mutating func remember(_ value: PersonalFact, temporary: Bool = false) -> Bool {
    guard policy.memory, !temporary, !value.text.trim.isEmpty, (1...7).contains(value.weekday),
      (0..<1440).contains(value.start), (1...1440).contains(value.duration)
    else { return false }
    var items = personal ?? []
    var copy = value
    copy.text = copy.text.trim
    copy.updated = Date()
    if let index = items.firstIndex(where: { $0.id == copy.id }) {
      items[index] = copy
    } else {
      items.append(copy)
    }
    personal = items
    return true
  }
  mutating func feedback(_ id: UUID, accepted: Bool) {
    guard canLearn, policy.feedback, tasks.contains(where: { $0.id == id && canPlan($0) }) else {
      return
    }
    graph.events.append(.init(subject: id, event: "recommend", value: accepted ? 1 : 0))
  }
}
struct Behavior {
  let tasks: [WorkTask], events: [Observation], sessions: [FocusSession], errors: [Double]
  init(_ d: Memory) {
    let eligible = d.canLearn ? d.tasks.filter { d.canPlan($0) } : []
    tasks = eligible
    let ids = Set(eligible.map(\.id))
    events = d.graph.events.filter { ids.contains($0.subject) }
    sessions = d.sessions.filter { $0.task.map(ids.contains) == true && $0.elapsed > 0 }
    errors = eligible.compactMap { t in
      guard t.done, let estimate = t.estimate, d.recorded(t) > 0 else { return nil }
      return d.recorded(t) / 60 - Double(estimate)
    }
  }
  var gaps: [Double] {
    let ordered = sessions.filter { $0.ended != nil }.sorted { $0.ended! < $1.ended! }
    return zip(ordered, ordered.dropFirst()).compactMap { a, b in
      guard let start = b.began else { return nil }
      let gap = start.timeIntervalSince(a.ended!)
      return gap >= 0 ? gap / 60 : nil
    }
  }
  static func median(_ input: [Double]) -> Double? {
    let a = input.filter(\.isFinite).sorted()
    return a.isEmpty ? nil : (a[(a.count - 1) / 2] + a[a.count / 2]) / 2
  }
  func values(_ key: String) -> [Double] { events.filter { $0.event == key }.map(\.value) }
  func rate(_ key: String) -> String {
    let v = values(key)
    return v.isEmpty ? "No observations" : "\(v.filter{$0==1}.count) of \(v.count)"
  }
  func metric(_ a: [Double]) -> String {
    guard a.count >= 3, let n = Self.median(a) else {
      return "Still learning · \(a.count) of 3 samples"
    }
    return String(format: "%.1f min median · %d samples", n, a.count)
  }
  func daily(_ metric: Int, ending: Date, calendar c: Calendar = .current) -> [Double?] {
    (0..<14).map { i in
      let date = c.date(byAdding: .day, value: i - 13, to: ending)!
      let e = events.filter { c.isDate($0.date, inSameDayAs: date) }
      if metric == 0 {
        let values = sessions.filter { $0.ended.map { c.isDate($0, inSameDayAs: date) } == true }
        return values.isEmpty ? nil : values.reduce(0.0) { $0 + $1.elapsed } / 60
      }
      if metric == 1 {
        return e.filter { $0.event == "startDelay" }.map(\.value).isEmpty
          ? nil : Self.median(e.filter { $0.event == "startDelay" }.map(\.value))
      }
      let count = e.filter { $0.event == "completed" }.count
      return count == 0 ? nil : Double(count)
    }
  }
}
