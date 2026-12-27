import SwiftUI

struct MemoryCenter: View {
  @ObservedObject var m: Companion
  @AppStorage("localFollowContext") var followContext = false
  @State var draft = PersonalFact()
  @State var message = ""
  var body: some View {
    SheetFrame(title: "Memory Center", m: m) {
      Toggle("Temporary conversation", isOn: $m.temporary).onChange(of: m.temporary) {
        draft = PersonalFact()
        message = ""
      }
      Text(
        "Temporary mode skips personal facts, recommendation learning and command history. Explicit task edits and focus time still save."
      ).font(.caption)
      Toggle("Use the previous local AI answer for follow-ups",isOn:$followContext)
        .onChange(of:followContext){ m.recentExchange=nil; m.exchangeID=UUID() }
      Text("One exchange stays in memory for three minutes. Only the local model receives it. Temporary mode turns this off.").font(.caption)
      Toggle("Use personal memories on this Mac", isOn: $m.data.policy.memory).onChange(
        of: m.data.policy.memory
      ) {
        if !m.data.policy.memory {
          draft = PersonalFact()
          message = ""
        }
      }
      Text(
        "Only entries you save here are remembered. They live in your local AXON data and its exports, outside the encrypted journal. Turning this off pauses use. Clear to erase."
      ).font(.caption)
      if m.data.policy.memory && !m.temporary {
        if followContext, let exchange=m.recentExchange {
          DisclosureGroup("Review last exchange") {
            Text(exchange)
            Button("Copy into memory draft") { draft=PersonalFact(text:exchange,source:"Saved conversation") }
            Button("Forget exchange"){m.recentExchange=nil; m.exchangeID=UUID()}
          }
        }
        TextField("A goal, course or preference", text: $draft.text, axis: .vertical).taskField()
        Picker("Category", selection: $draft.kind) {
          ForEach(PersonalFact.Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        if draft.kind == .weekly {
          Picker("Every", selection: $draft.weekday) {
            ForEach(1...7, id: \.self) { Text(Calendar.current.weekdaySymbols[$0 - 1]).tag($0) }
          }
          Stepper(
            String(format: "Start %02d:%02d", draft.start / 60, draft.start % 60),
            value: $draft.start, in: 0...1435, step: 5)
          Stepper("Duration · \(draft.duration) min", value: $draft.duration, in: 5...720, step: 5)
        }
        HStack {
          Button("Confirm and save") {
            if m.data.remember(draft) {
              draft = PersonalFact()
              message = m.error.nonEmpty ?? "Saved on this Mac."
            }
          }.buttonStyle(TaskButton(selected: true)).disabled(draft.text.trim.isEmpty)
          Button("Clear draft") { draft = PersonalFact() }
          Text(message)
        }
        ForEach(m.data.personal ?? []) { f in
          VStack(alignment: .leading) {
            Text(f.text).font(.headline)
            Text(
              f.kind.rawValue + " · " + f.source + " · Created " + f.created.formatted()
                + " · Updated " + f.updated.formatted()
            ).font(.caption)
            HStack {
              Button("Edit") { draft = f }
              Button("Delete") {
                m.data.personal?.removeAll { $0.id == f.id }
                if draft.id == f.id { draft = PersonalFact() }
              }
            }
          }.padding(12).frame(maxWidth: .infinity, alignment: .leading).taskSurface()
        }
      }
      Button("Clear all personal memories") {
        if m.confirm("Delete all saved personal entries, including weekly commitments?", "Clear") {
          m.data.personal = nil
          draft = PersonalFact()
        }
      }
      PlanningControls(m: m)
      Button("Sources and learning") { m.panel = .access }
    }.onAppear {
      if let value = m.pendingFact {
        draft = value
        m.pendingFact = nil
      }
    }
  }
}
struct PlanningControls: View {
  @ObservedObject var m: Companion
  var body: some View {
    DisclosureGroup("Working hours, personalization and scoring") {
      VStack(alignment: .leading, spacing: 12) {
        Stepper(
          "Work from \(m.data.policy.start):00", value: $m.data.policy.start,
          in: 0...(m.data.policy.end - 1))
        Stepper(
          "Until \(m.data.policy.end):00", value: $m.data.policy.end,
          in: (m.data.policy.start + 1)...24)
        TaskFlow {
          ForEach(1...7, id: \.self) { i in
            Button(Calendar.current.shortWeekdaySymbols[i - 1]) {
              var p = m.data.policy
              if !p.weekdays.insert(i).inserted { p.weekdays.remove(i) }
              m.data.policy = p
            }.buttonStyle(TaskButton(selected: m.data.policy.weekdays.contains(i)))
          }
        }
        Stepper(
          "Recovery between blocks · \(m.data.policy.recovery) min", value: $m.data.policy.recovery,
          in: 0...60, step: 5)
        Toggle("Protect time every day", isOn: $m.data.policy.protectedHours)
        if m.data.policy.protectedHours {
          Stepper(
            "From \(m.data.policy.protectStart):00", value: $m.data.policy.protectStart,
            in: 0...(m.data.policy.protectEnd - 1))
          Stepper(
            "Until \(m.data.policy.protectEnd):00", value: $m.data.policy.protectEnd,
            in: (m.data.policy.protectStart + 1)...24)
        }
        Toggle("Use imported calendar intervals", isOn: $m.data.policy.useCalendar)
        Toggle("Learn from interactions and focus history", isOn: $m.data.preferences.personalize)
        Toggle("Use history in the engine", isOn: $m.data.policy.useHistory)
        Toggle("Remember recommendation choices", isOn: $m.data.policy.feedback).disabled(
          !m.data.canLearn)
        Text(
          "Engineering weights are normalized by their total. All zero restores the default calculation."
        ).font(.caption)
        ForEach(CognitivePreferences.labels.indices, id: \.self) { i in
          Stepper(
            "\(CognitivePreferences.labels[i]) · \(m.data.policy.weights[i])",
            value: $m.data.policy.weights[i], in: 0...100, step: 5)
        }
        Button("Reset weights and show hidden tasks") {
          m.data.policy.weights = CognitivePreferences.baseline
          m.data.policy.hidden = []
        }
      }.padding(10)
    }
  }
}
struct Insights: View {
  @ObservedObject var m: Companion
  @State var metric = 0
  @State var selected = 13
  var body: some View {
    let b = Behavior(m.data)
    let series = b.daily(metric, ending: m.now)
    let peak = max(1, series.compactMap { $0 }.map { abs($0) }.max() ?? 0)
    DisclosureGroup("Behavioral insights · permitted tasks") {
      VStack(alignment: .leading, spacing: 9) {
        Picker("Last 14 days", selection: $metric) {
          Text("Focus minutes").tag(0)
          Text("Start delay").tag(1)
          Text("Completions").tag(2)
        }.pickerStyle(.segmented)
        HStack(alignment: .bottom, spacing: 5) {
          ForEach(0..<14, id: \.self) { i in
            let v = series[i]
            Button {
              selected = i
            } label: {
              RoundedRectangle(cornerRadius: 4).fill(
                i == selected ? Ocean.accent : Ocean.muted.opacity(v == nil ? 0.16 : 0.8)
              ).frame(height: 6 + 60 * abs(v ?? 0) / peak)
            }.buttonStyle(.plain).accessibilityLabel(
              "Day \(i+1) · " + (v.map { String(format: "%.1f", $0) } ?? "No record"))
          }
        }.frame(height: 70, alignment: .bottom)
        Text(
          Calendar.current.date(byAdding: .day, value: selected - 13, to: m.now)!.formatted(
            date: .abbreviated, time: .omitted) + " · "
            + (series[selected].map { String(format: "%.1f", $0) } ?? "No record"))
        let thisWeek = series.suffix(7).compactMap { $0 }
        let prior = series.prefix(7).compactMap { $0 }
        if thisWeek.count >= 3 && prior.count >= 3 {
          Text(
            String(
              format: "Mean per observed day · last week %.1f (n=%d) · previous %.1f (n=%d)",
              thisWeek.reduce(0, +) / Double(thisWeek.count), thisWeek.count,
              prior.reduce(0, +) / Double(prior.count), prior.count))
        } else {
          Text("Weekly comparison needs three observed days in each seven-day window.").font(
            .caption)
        }
        Text("Completed · \(b.tasks.filter(\.done).count) of \(b.tasks.count) eligible tasks")
        Text("Actual minus estimate · " + b.metric(b.errors))
        Text("Start delay · " + b.metric(b.values("startDelay")))
        Text("Active session · " + b.metric(b.sessions.map { $0.elapsed / 60 }))
        Text(
          "Paused \(b.values("paused").count) · Resumed \(b.values("resume").count) · Deferred \(b.values("postpone").count)"
        )
        Text("Between sessions · " + b.metric(b.gaps))
        DisclosureGroup("Activity by time of day") {
          ForEach(0..<7, id: \.self) { i in
            let day = Calendar.current.date(byAdding: .day, value: i - 6, to: m.now)!
            HStack {
              Text(day.formatted(.dateTime.weekday())).frame(width: 44)
              ForEach(0..<6, id: \.self) { h in
                let count = b.events.filter {
                  $0.event == "completed" && Calendar.current.isDate($0.date, inSameDayAs: day)
                    && Calendar.current.component(.hour, from: $0.date) / 4 == h
                }.count
                Text(count == 0 ? "–" : String(count)).frame(maxWidth: .infinity).padding(4)
                  .background(
                    Ocean.accent.opacity(min(0.4, 0.03 + Double(count) * 0.1)),
                    in: RoundedRectangle(cornerRadius: 5)
                  ).help("\(h*4)–\(h*4+4) h · \(count) recorded completions")
              }
            }
          }
          Text("Recorded completions · four-hour columns from midnight, local time").font(.caption)
        }
        Text("Started vs. started or declined · " + b.rate("recommend"))
        Text("Rated helpful · " + b.rate("helpful"))
        let delays = b.values("startDelay")
        Text(
          "Within 15 minutes · \(delays.filter{abs($0)<=15}.count) of \(delays.count) scheduled starts"
        )
        ForEach(Dictionary(grouping: b.tasks, by: \.category).keys.sorted(), id: \.self) { name in
          let group = b.tasks.filter { $0.category == name }
          Text(
            "\(name.nonEmpty ?? "Uncategorized") · \(group.filter(\.done).count) of \(group.count) completed"
          )
        }
        DisclosureGroup("How was this calculated?") {
          Text(
            "Each bar uses recorded local days. Height shows magnitude. Select for the signed value. Focus sums active minutes by session end. Delay is the median of actual start minus the nearest approved start, in minutes. Completion counts use retained events. Task totals include completed and open nonprivate tasks. Duration errors require a completed task with both an estimate and recorded time. Blank days have no observations."
          ).font(.caption)
        }
      }
    }
  }
}
