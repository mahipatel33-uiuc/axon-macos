import SwiftUI

struct Home: View {
  @ObservedObject var m: Companion
  @FocusState var typing: Bool
  @Environment(\.colorSchemeContrast) var contrast
  var prefs: UserPreferences { m.data.preferences }
  var body: some View {
    VStack(spacing: 12) {
      if !m.compact {
        HStack {
          Logo()
          Text("AXON").font(.system(size: 23, weight: .medium)).tracking(3)
          Spacer()
          Button {
            m.openJournal()
          } label: {
            Label("Journal", systemImage: "book.closed").font(.system(size: 14, weight: .medium))
              .foregroundStyle(Ocean.foam)
          }.buttonStyle(.plain).padding(.trailing, 12).accessibilityLabel("Open AXON Journal")
          Button {
            m.panel = .settings
          } label: {
            Text(m.initials).font(.headline).foregroundStyle(Ocean.foam).frame(
              width: 40, height: 40
            ).background(Ocean.teal, in: Circle())
          }.buttonStyle(.plain).accessibilityLabel("Profile and settings")
            .popover(
              isPresented: Binding(
                get: { m.panel == .settings },
                set: { if !$0 && m.panel == .settings { m.panel = nil } })
            ) { SettingsView(m: m) }
        }
      }
      ChimeStopButton(alert: m.timerAlert)
      ViewThatFits(in: .vertical) {
        content.fixedSize(horizontal: false, vertical: true)
        ScrollView { content.padding(3) }
      }
      if !m.compact { Spacer(minLength: 0) }
    }.padding(m.compact ? 16 : 34)
      .font(.system(size: 15 * prefs.scale)).foregroundStyle(Ocean.pearl)
      .frame(maxWidth: .infinity, maxHeight: .infinity).background(Ocean.backdrop.ignoresSafeArea())
      .preferredColorScheme(.dark).tint(Ocean.accent)
      .sheet(
        isPresented: Binding(
          get: { m.panel != nil && m.panel != .settings },
          set: { if !$0 && m.panel != .settings { m.panel = nil } })
      ) {
        if m.panel == .agent { AgentView(m:m,scenario:m.scenarioSeed,compare:m.compareSeed) } else if m.panel == .memoryCenter { MemoryCenter(m:m) } else if m.panel == .tasks || m.panel == .task {
          TaskBoardView(m:m)
        } else if m.panel == .incubate {
          Incubator(m: m)
        } else if m.panel == .timeline {
          TimelineViewAX(m: m)
        } else if m.panel == .preview {
          WorkspacePreview(m: m)
        } else if m.panel == .atlas {
          Atlas(m: m)
        } else if m.panel == .access {
          AccessView(m: m)
        } else {
          Editor(m: m)
        }
      }
      .onReceive(m.requestFocus) { typing = true }
      .onAppear { typing = true }
      .onExitCommand { if m.noteMode || m.simple { m.normal() } else { m.dismiss() } }
  }
  var content: some View {
    VStack(alignment: .leading, spacing: m.compact ? 10 : 20) {
      if !m.compact {
        if m.simple {
          HStack {
            Text("One thing for now").font(.title)
            Spacer()
            Button("Return to normal") { m.normal() }.buttonStyle(.plain).foregroundStyle(
              Ocean.foam)
          }
        } else {
          VStack(alignment: .leading, spacing: 6) {
            Text(m.greeting).font(.system(size: 35 * prefs.scale, weight: .medium)).lineLimit(2)
            Text(
              m.current == nil
                ? "What would you like to accomplish today?" : "Let’s pick up where you left off."
            ).foregroundStyle(Ocean.muted)
          }.padding(.vertical, 6)
        }
        if !m.answering {
          if m.simple && !m.isRunning {
            Intelligence(m:m,small:true)
          } else { card }
        }
      }
      command
      if !m.error.isEmpty { Text(m.error).foregroundStyle(Ocean.pearl) }
      if m.feedback == "Waiting for local model…" || m.feedback == "Checking live sources…" {
        Button("Cancel question") { m.modelAnswer?.cancel(); m.tell("Cancelled.") }
      }
      if !m.feedback.isEmpty {
        Text(m.feedback).foregroundStyle(Ocean.foam).textSelection(.enabled).accessibilityLabel(
          "Response, " + m.feedback)
      }
      if m.answering, let result = m.liveResult, !result.hits.isEmpty {
        VStack(alignment:.leading,spacing:5) {
          Text("Bing · checked " + result.checked.formatted(date:.omitted,time:.shortened)).foregroundStyle(Ocean.muted)
          ForEach(result.hits.indices,id:\.self) { i in
            let hit = result.hits[i]
            Link(destination:hit.url) {
              Text("[\(i+1)] " + (hit.url.host ?? "") + " · " + hit.title).lineLimit(1)
            }
          }
        }.font(.caption)
      } else if m.answering, let result = m.liveResult, let url = result.url {
        HStack {
          Link(destination:url) {
            Label(result.source,systemImage:"arrow.up.right.square")
          }
          if let news = result.secondURL {
            Link("Google News",destination:news)
          }
          Spacer()
          Text("Checked " + result.checked.formatted(date:.omitted,time:.shortened))
            .foregroundStyle(Ocean.muted)
        }.font(.caption)
      }
      if !m.compact && m.answering {
        Button("Dismiss answer") { m.modelAnswer?.cancel(); m.feedback = ""; m.requestFocus.send() }
          .buttonStyle(.plain).foregroundStyle(Ocean.muted)
        card
      }
      if !m.compact && !m.simple && !m.answering && !m.noteMode && m.data.graph.suggestions { Intelligence(m:m) }
      if m.running { Button("Cancel workflow") { m.cancel() } }
      if m.noteMode {
        HStack {
          ProjectPicker(m: m, selection: $m.noteProject)
          Button("Cancel note") { m.normal() }
        }
      }
      if !m.compact && !m.simple {
        ViewThatFits {
          HStack(spacing: 12) { actions }
          TaskFlow { actions }
        }
      }
    }
  }
  @ViewBuilder var actions: some View {
    Pill(title:"Tasks",icon:"checklist") { m.todayOnly = false; m.panel = .tasks }
    Pill(title: "Focus", icon: "timer") { m.focusOptions() }
    Pill(title: "Quick note", icon: "square.and.pencil") { m.beginNote() }
    Pill(title: "I’m overwhelmed", icon: "water.waves") { m.simplify() }
  }
  var card: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("CURRENT FOCUS").font(.system(size: 11 * prefs.scale, weight: .semibold)).tracking(1.7)
          .foregroundStyle(Ocean.accent)
        Spacer()
        Text(m.timeLabel).monospacedDigit()
        Menu {
          Button("Save progress") { m.checkpoint() }.disabled(m.current == nil)
          Button("Restore workspace") { m.restore() }.disabled(
            m.current?.saved?.resources.isEmpty != false)
          Button("Edit task and steps") { m.edit(m.current) }
          Button("Complete task") { m.complete() }.disabled(m.current == nil)
          Button("Stop session") { m.stop() }.disabled(m.data.active == nil)
          Button("Bookmark context") { m.capture(true) }
          Button("Context timeline") { m.contextCommand("timeline") }
          Button("Notes") { m.panel = .notes }
        } label: {
          Image(systemName: "ellipsis.circle")
        }.menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Focus options")
      }
      Text(m.current?.title ?? (m.data.active == nil ? "What’s your first task?" : "Open focus"))
        .font(.system(size: 24 * prefs.scale, weight: .medium)).lineLimit(2)
      if !m.simple, let last = m.current?.saved?.last, !last.isEmpty {
        Text("Last time · " + last).lineLimit(2).foregroundStyle(Ocean.muted)
      }
      if m.recoveryAt != nil {
        Text("Returning to your saved task").foregroundStyle(Ocean.foam)
        if let project = m.current?.project, m.data.graph.scopes.contains(.notes),
          let n = m.data.notes.first(where: {
            $0.project == project && m.data.graph.nodes[$0.id] != nil
          })
        {
          Text(n.text).lineLimit(1)
        }
        if let s = m.current?.saved, !s.resources.isEmpty {
          Button("Review saved resources") { m.restore() }
        }
        Button("Dismiss recovery") { m.recoveryAt = nil }
      } else if let suggestion = m.suggestion, !m.isRunning, m.data.graph.suggestions, !m.simple {
        HStack {
          Text(suggestion)
          Button("Review") {
            m.observe("accepted")
            if suggestion.hasSuffix("workspace?") {
              m.preview(PredictiveWorkspaceEngine.offer(m.data))
            } else {
              m.simplify()
            }
          }
          Button("Dismiss") {
            m.observe("dismissed")
            m.suggestion = nil
          }
          Button("Never") {
            if let id = m.current?.id { m.data.graph.muted.insert(id) }
            m.suggestion = nil
          }
        }
      }
      if let event = m.strategyFeedback, m.data.preferences.personalize,
        m.data.preferences.retention > 0
      {
        HStack {
          Text("Was this return helpful?")
          Button("Yes") {
            m.observe(event)
            m.strategyFeedback = nil
          }
          Button("No") {
            m.observe(event, value: -1)
            m.strategyFeedback = nil
          }
          Button("Skip") { m.strategyFeedback = nil }
        }
      }
      Text(m.next).foregroundStyle(Ocean.muted).lineLimit(3)
      HStack(spacing: 24) {
        Button {
          m.primary()
        } label: {
          Label(
            m.recoveryAt == nil
              ? m.primaryTitle
              : m.isRunning
                ? "Continue"
                : (m.data.active == nil
                  || AttentionRecoveryEngine.strategy(m.data) == "Five minutes"
                  ? "Resume for 5 minutes" : "Resume work"),
            systemImage: m.isRunning ? "pause" : "arrow.up.right")
        }.buttonStyle(ActionStyle(primary: true))
        Button(m.simple ? "Choose a smaller task" : "Change task") {
          m.todayOnly = false
          m.panel = .tasks
        }.buttonStyle(.plain)
      }.padding(.top, 10)
      if m.simple && m.isRunning {
        Button("Switch to five minutes") { m.start(5) }.buttonStyle(.plain).foregroundStyle(
          Ocean.foam)
      }
    }.padding(Ocean.inset)
      .background(alignment: .bottomTrailing) {
        GeometryReader { g in
          Surf().frame(width: g.size.width * 0.48, height: g.size.height * 0.58).position(
            x: g.size.width * 0.76, y: g.size.height * 0.71)
        }
      }
      .background(
        LinearGradient(
          colors: [Ocean.teal, Ocean.marine], startPoint: .topLeading, endPoint: .bottomTrailing)
      )
      .clipShape(RoundedRectangle(cornerRadius: 22)).overlay(
        RoundedRectangle(cornerRadius: 22).stroke(contrast == .increased ? Ocean.muted : Ocean.line)
      )
  }
  var command: some View {
    HStack(spacing: 12) {
      if m.compact {
        Logo()
      } else {
        Image(systemName: m.noteMode ? "pencil" : "chevron.right").foregroundStyle(Ocean.accent)
      }
      TextField(
        "Command", text: $m.input,
        prompt: Text(m.noteMode ? "Capture a thought…" : "Ask a question or enter a command…")
          .foregroundColor(Ocean.hint)
      ).textFieldStyle(.plain).focused($typing).onSubmit { m.submit() }.accessibilityLabel(
        m.noteMode ? "Note" : "Command")
      CommandMicrophone(voice:m.voice)
      if m.compact && m.data.active != nil { Text(m.timeLabel).monospacedDigit() }
      Button {
        m.submit()
      } label: {
        Image(systemName: "arrow.up").font(.headline).frame(width: 34, height: 34).background(
          Ocean.accent.opacity(0.15), in: Circle()
        ).foregroundStyle(Ocean.accent)
      }.buttonStyle(.plain).accessibilityLabel("Submit")
      if m.compact {
        Button {
          m.show(false)
        } label: {
          Image(systemName: "arrow.up.left.and.arrow.down.right")
        }.buttonStyle(.plain).accessibilityLabel("Expand AXON")
      }
    }.padding(.horizontal, 16).padding(.vertical, 13).background(
      Ocean.sea, in: RoundedRectangle(cornerRadius: 16)
    ).overlay(
      RoundedRectangle(cornerRadius: 16).stroke(
        typing ? Ocean.accent : Ocean.line, lineWidth: typing ? 1.5 : 1))
  }
}

private struct ChimeStopButton: View {
  @ObservedObject var alert: TimerAlert
  var body: some View {
    if alert.ringing {
      Button { alert.stop() } label: {
        Label("Stop sound", systemImage: "bell.slash.fill")
      }.buttonStyle(.borderedProminent)
    }
  }
}

private struct CommandMicrophone: View {
  @ObservedObject var voice: Voice
  var body: some View {
    HStack(spacing:8) {
      if !voice.muted {
        Button { voice.start() } label: {
          Image(systemName:"mic").foregroundStyle(Ocean.foam)
        }.accessibilityLabel("Speak a command").help("Speak a command")
      }
      let label = voice.muted ? "Turn Microphone On" : "Turn Microphone Off"
      Button { voice.muted.toggle() } label: {
        Label(voice.muted ? "Off" : "On",systemImage:voice.muted ? "mic.slash.fill" : "power")
          .font(.caption.weight(.semibold)).foregroundStyle(voice.muted ? Ocean.foam : Ocean.accent)
          .padding(.horizontal,6).padding(.vertical,4).background(Ocean.accent.opacity(0.12),in:Capsule())
      }.accessibilityLabel(label).help(label)
    }.buttonStyle(.plain)
  }
}
