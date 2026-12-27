import SwiftUI

struct Intelligence: View {
  @ObservedObject var m: Companion
  var small = false
  var limit = 240
  @State private var skip = 0
  @State private var expanded = false
  @State private var dismissed = Set<UUID>()
  @State private var pausedUntil = Date.distantPast
  var body: some View {
    let ctx = m.context(m.now)
    let next = ctx.commitments(m.now).first { $0.interval.end > m.now }
    let window = ctx.openings(m.now, from: m.now).first
    let available = window?.start == m.now ? Int((window?.duration ?? 0) / 60) : 0
    let choices = ctx.immediate(small ? 5 : limit).filter { !dismissed.contains($0.id) }
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label(small ? "One small step" : "AXON Intelligence", systemImage: "sparkles").font(
          .headline
        ).foregroundStyle(Ocean.foam)
        Spacer()
        Button("Agent Mode") { m.openAgent() }.keyboardShortcut("p", modifiers: [.command, .shift])
      }
      if pausedUntil > m.now {
        Text("Suggestions paused until " + pausedUntil.formatted(date: .omitted, time: .shortened))
        Button("Show suggestions") { pausedUntil = .distantPast }
      } else {
        Text(
          "\(available) min open before task reservations"
            + (next.map {
              " · " + $0.label + " " + $0.interval.start.formatted(date: .omitted, time: .shortened)
            } ?? " · Based on known commitments")
        ).font(.caption).foregroundStyle(Ocean.muted)
        if let message = ctx.adjustment, !small {
          Text(message).foregroundStyle(Ocean.foam).font(.caption)
        }
        if m.isRunning {
          Text(
            "Current Focus is protected until "
              + (ctx.currentEnd ?? m.now).formatted(date: .omitted, time: .shortened))
        } else if let pick = choices.isEmpty ? nil : choices[skip % choices.count] {
          Text(pick.task.title).font(.title3.weight(.medium))
          Text(pick.step).lineLimit(3)
          Text(pick.reason).foregroundStyle(Ocean.foam).font(.callout)
          TaskFlow {
            Button(small ? "Start small · \(pick.minutes)m" : "Start focus · \(pick.minutes)m") {
              m.beginSuggested(pick)
            }.buttonStyle(TaskButton(selected: true))
            Button(small ? "Choose another" : "Alternatives") {
              skip += 1
              expanded = false
            }.disabled(choices.count < 2)
            Button("Break it down") {
              m.edit(pick.task)
              m.suggestSteps = true
            }
            Button("Why this?") { expanded.toggle() }
            Button("Not now") {
              dismissed.insert(pick.id)
              if !m.temporary { m.data.feedback(pick.id, accepted: false) }
            }
          }
          if expanded {
            Text(pick.evidence).font(.caption)
            Text(
              "Weighted fit \(Int(pick.score*100))/100 · engineering heuristic, not a probability. Focus ends around "
                + m.now.addingTimeInterval(Double(pick.minutes) * 60).formatted(
                  date: .omitted, time: .shortened)
            ).font(.caption)
            TaskFlow {
              if m.data.canLearn && m.data.policy.feedback && !m.temporary {
                Button("Helpful") {
                  m.data.graph.events.append(.init(subject: pick.id, event: "helpful", value: 1))
                  expanded = false
                }
              }
              if m.data.canLearn && m.data.policy.feedback && !m.temporary {
                Button("Not helpful") {
                  m.data.graph.events.append(.init(subject: pick.id, event: "helpful", value: 0))
                  expanded = false
                }
              }
              Button("Adjust preferences") { m.panel = .memoryCenter }
              Button("Stop suggesting this") { m.data.policy.hidden.insert(pick.id) }
            }
          }
        } else {
          Text(
            ctx.tasks.isEmpty
              ? "Add a task to get a next step."
              : "No ready task fits this opening. Review plans, prerequisites or splitting."
          ).foregroundStyle(Ocean.muted)
          if let window, window.start > m.now {
            Text("Next opening today · " + window.start.formatted(date: .omitted, time: .shortened))
              .font(.caption)
          }
          if small,
            let t = ctx.tasks.first(where: {
              !ctx.policy.hidden.contains($0.id)
                && ($0.dependencies ?? []).isSubset(of: ctx.completed) && !dismissed.contains($0.id)
            })
          {
            Button("Break down “" + String(t.title.prefix(32)) + "”") {
              m.edit(t)
              m.suggestSteps = true
            }
          }
          if !dismissed.isEmpty { Button("Restore suggestions") { dismissed = [] } }
        }
        TaskFlow {
          Button(small ? "Simplify my schedule" : "Schedule") {
            m.openAgent(Scenario(days: small ? 1 : 7))
          }
          if small {
            Button("Take a break") { pausedUntil = Date().addingTimeInterval(300) }
            Button("Return to dashboard") { m.normal() }
          } else {
            Button("Second Brain") { m.openMap("library") }
            Button("Memory") { m.panel = .memoryCenter }
          }
        }
        if !small {
          DisclosureGroup("Today’s energy and workload") {
            HStack {
              Picker(
                "Energy",
                selection: Binding(get: { ctx.energy }, set: { value in report(energy: value) })
              ) { levels }
              Picker(
                "Workload",
                selection: Binding(get: { ctx.load }, set: { value in report(load: value) })
              ) { levels }
            }.padding(.vertical, 5)
            Text("Optional self-report. Returns to neutral tomorrow.").font(.caption)
          }
        }
      }
    }.buttonStyle(TaskButton()).padding(16).frame(maxWidth: .infinity, alignment: .leading)
      .background(alignment: .topTrailing) { Surf().frame(width: 180, height: 56).opacity(0.6) }
      .taskSurface()
  }
  @ViewBuilder var levels: some View {
    Text("Low").tag(1)
    Text("Neutral").tag(2)
    Text("High").tag(3)
  }
  func report(energy: Int? = nil, load: Int? = nil) {
    let ctx = m.context(m.now)
    var p = m.data.policy
    p.energy = energy ?? ctx.energy
    p.load = load ?? ctx.load
    p.reported = Date()
    m.data.policy = p
  }
}
struct DependencyEditor: View {
  @ObservedObject var m: Companion
  var body: some View {
    DisclosureGroup("Planning and prerequisites") {
      VStack(alignment: .leading, spacing: 9) {
        Toggle(
          "Can split across sessions",
          isOn: Binding(get: { m.draft.divisible == true }, set: { m.draft.divisible = $0 }))
        Text("Open subtasks also allow shorter sessions. Select tasks that must finish first.")
          .font(.caption)
        ForEach(m.data.tasks.filter { $0.id != m.draft.id && m.data.canPlan($0) }) { other in
          Toggle(
            other.title,
            isOn: Binding(
              get: { m.draft.dependencies?.contains(other.id) == true },
              set: { on in
                var ids = m.draft.dependencies ?? []
                if on { ids.insert(other.id) } else { ids.remove(other.id) }
                m.draft.dependencies = ids
              })
          ).disabled(m.data.depends(other.id, on: m.draft.id))
        }
        if !(m.draft.dependencies ?? []).isEmpty {
          Button("Clear prerequisites") { m.draft.dependencies = nil }
        }
        if let slots = m.draft.blocks, !slots.isEmpty {
          ForEach(slots, id: \.start) { s in
            Text(s.start.formatted() + " – " + s.end.formatted(date: .omitted, time: .shortened))
          }
          Button("Clear time blocks") { m.draft.blocks = nil }
        }
        let estimate = m.context(m.now).remaining(m.draft)
        Text("\(estimate.minutes) min remaining · " + estimate.source).font(.caption)
      }.padding(.vertical, 10)
    }
  }
}
