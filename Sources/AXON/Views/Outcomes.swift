import SwiftUI

struct Outcomes: View {
  @ObservedObject var m: Companion
  @State private var effort = 3
  var events: [Observation] {
    let project = m.current?.project
    let ids = Set(m.data.tasks.filter { $0.project == project }.map(\.id)).union(
      m.data.graph.visible(project).map(\.id))
    return m.data.graph.events.filter { ids.contains($0.subject) }
  }
  func median(_ name: String) -> String {
    let seconds = events.filter { $0.event == name && $0.value > 0 }.map(\.value).sorted()
    guard !seconds.isEmpty else { return "No observations" }
    let middle = (seconds[(seconds.count - 1) / 2] + seconds[seconds.count / 2]) / 2
    return "\(Int(middle.rounded())) s across \(seconds.count) observations"
  }
  var body: some View {
    DisclosureGroup("Optional feedback and observations") {
      VStack(alignment: .leading, spacing: 8) {
        Text(
          "Only the current project or unassigned items are summarized. Times are medians of recorded interactions."
        ).font(.caption)
        Text("Selection to start · " + median("start"))
        Text("Recovery to resume · " + median("resumed"))
        Text("Workspace preview to opening · " + median("workspaceSeconds"))
        Text(
          "Suggestions reviewed · \(events.filter{$0.event=="accepted"}.count) · Dismissed · \(events.filter{$0.event=="dismissed"}.count)"
        )
        if m.data.preferences.personalize && m.data.preferences.retention > 0 && m.data.graph.allows(m.current?.project) {
          let sampled = m.data.tasks.filter { $0.done && $0.project == m.current?.project && $0.estimate != nil && m.data.recorded($0) > 0 }
          if !sampled.isEmpty {
            let estimate = sampled.reduce(0) { $0 + ($1.estimate ?? 0) }
            let actual = sampled.reduce(0.0) { $0 + m.data.recorded($1) }
            Text("Across \(sampled.count) completed tasks · \(estimate) min estimated · \(Int((actual/60).rounded())) min recorded")
          }
          let delays = Dictionary(grouping:events.filter { $0.event == "postpone" },by: \.subject)
          Text("Tasks postponed more than once · \(delays.values.filter { $0.count > 1 }.count)")
          let hours = Dictionary(grouping:events.filter { $0.event == "completed" }) { Calendar.current.component(.hour,from:$0.date) }
          if let peak = hours.max(by:{$0.value.count < $1.value.count}), peak.value.count >= 3 {
            Text("Most recorded completions · \(peak.key)–\(peak.key + 1) h · \(peak.value.count) tasks")
          }
        }
        Text("Tasks completed · \(events.filter{$0.event=="completed"}.count)")
        Text("Reported successful retrievals · \(events.filter{$0.event=="retrieved"}.count)")
        let reviews = events.filter { $0.event == "connectionReview" }
        Text(
          "Rejected links · \(reviews.filter{$0.value==0}.count) of \(reviews.count) reviewed. Rejection does not prove a link is wrong."
        )
        let votes = events.filter { $0.event.hasSuffix("Helpful") || $0.event == "relevance" }
        Text("Positive feedback · \(votes.filter{$0.value>0}.count) of \(votes.count) responses")
        if let t = m.current, m.data.graph.allows(t.project) {
          Stepper("Reported effort · \(effort) of 5", value: $effort, in: 1...5)
          Button("Record for " + t.title) { m.observe("effort", value: Double(effort)) }
          if let last = events.last(where: { $0.subject == t.id && $0.event == "effort" }) {
            Text("Last report · \(Int(last.value)) of 5")
          }
        }
      }.padding(8)
    }
  }
}
