import SwiftUI

struct SettingsView: View {
  @ObservedObject var m: Companion
  @AppStorage("timerTone") private var tone = "Glass"
  @AppStorage("timerVolume") private var volume = 0.55
  @AppStorage("timerSilent") private var silent = false
  @AppStorage("timerSingle") private var single = false
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 15) {
        Text("Profile").font(.title2)
        TextField("Preferred name", text: $m.data.profile.name)
        VoiceSettings(voice:m.voice)
        DisclosureGroup("Appearance") {
          Toggle("Keep above other windows", isOn: $m.data.preferences.floating).onChange(
            of: m.data.preferences.floating
          ) { m.configure() }
          Slider(value: $m.data.preferences.scale, in: 1...1.4, step: 0.1) { Text("Text size") }
        }
        DisclosureGroup("Focus preferences") {
          Stepper(
            "Focus · \(m.data.preferences.minutes) min", value: $m.data.preferences.minutes,
            in: 1...240)
          Toggle("Sound when focus ends", isOn:Binding(
            get:{ !silent },set:{ silent = !$0; m.timerAlert.stop() }))
          if !silent {
            Picker("Alert",selection:$tone) {
              ForEach(TimerAlert.choices,id:\.self) { Text($0 == "Glass" ? "Glass chime" : $0).tag($0) }
            }.onChange(of:tone) { m.timerAlert.stop() }
            Slider(value:$volume,in:0...1) { Text("Volume") }
              .accessibilityValue("\(Int(volume*100)) percent")
              .onChange(of:volume) { m.timerAlert.stop() }
            Toggle("Repeat softly for 10 seconds",isOn:Binding(
              get:{ !single },set:{ single = !$0; m.timerAlert.stop() }))
            HStack {
              Button("Preview") { m.timerAlert.ring() }.disabled(volume == 0)
              Button("Stop sound") { m.timerAlert.stop() }
            }
          }
          Toggle("Ask where I paused", isOn: $m.data.preferences.askOnPause)
          Button("Learning and privacy…") { m.panel = .access }
        }
        DisclosureGroup("Permissions") {
          Toggle("Launch applications", isOn: $m.data.preferences.allowApps)
          Toggle("Open selected documents and folders", isOn: $m.data.preferences.allowFiles)
          Text("Only select resources you trust. Your Mac may request additional access.").font(
            .caption)
        }
        Button("Agent Mode"){m.openAgent()}
        Button("Second Brain"){m.openMap("library")}
        Button("Memory Center and planning"){ m.panel = .memoryCenter }
        Button("Thought Pattern Mapping") { m.openMap() }
        Button("Sources and personalization") { m.panel = .access }
        Button("Workspace routines") { m.panel = .routines }
        Button("Projects") { m.panel = .projects }
        Button("Search memory and reminders") {
          m.query = ""
          m.panel = .search
        }
        Picker(
          "Shortcut",
          selection: Binding(
            get: { m.data.preferences.shortcut },
            set: { n in
              if m.shortcut(n) {
                m.data.preferences.shortcut = n
              } else {
                m.notify("Shortcut in use. Choose another combination.")
              }
            })
        ) { ForEach(Shortcut.names.indices, id: \.self) { Text(Shortcut.names[$0]).tag($0) } }
        DisclosureGroup("Memory and privacy") {
          Stepper(
            "History · \(m.data.preferences.retention) days", value: $m.data.preferences.retention,
            in: 0...365
          ).onChange(of: m.data.preferences.retention) { m.data.prune(Date()) }
          Button("Reset session history") {
            if m.confirm("Forget previous session times?", "Reset") { m.data.sessions = [] }
          }
          Button("Export local data…") {
            guard m.confirm("Export local data, including saved personal memories, to an unencrypted JSON file?", "Continue") else{return}
            let panel = NSSavePanel()
            panel.nameFieldStringValue = "AXON.json"
            if panel.runModal() == .OK, let url = panel.url {
              do { try JSONEncoder().encode(m.data).write(to: url, options: .atomic) } catch {
                m.notify(error.localizedDescription)
              }
            }
          }
          Button("Delete assistant data…", role: .destructive) {
            if m.confirm(
              "Erase local assistant tasks, notes, sessions, settings and history? Journal has its own deletion controls and will remain, along with files and exports.",
              "Erase AXON")
            {
              do {
                m.workflow.cancel()
                m.running = false
                m.locked = true
                try m.store.erase()
                m.voice.forgetWake()
                m.data = Memory()
                m.locked = false
                m.error = ""
                m.input = ""
                m.query = ""
                m.normal()
                m.panel = nil
                m.configure()
                _ = m.shortcut(4)
                if !m.shortcut(0) { m.data.preferences.shortcut = 4 }
                for key in ["CompactFrame", "ExpandedFrame"] {
                  UserDefaults.standard.removeObject(forKey: key)
                }
              } catch { m.error = "Deletion failed. " + error.localizedDescription }
            }
          }
        }
        Button("Activity history") { m.panel = .history }
        DisclosureGroup("About AXON") {
          Text(
            "AXON 2.5 · Local desktop companion. Type help for commands. Reminders appear while AXON is running."
          )
        }
      }.padding(20)
    }.frame(width: 355, height: 480).preferredColorScheme(.dark).tint(Ocean.accent)
  }
}
struct ProjectPicker: View {
  @ObservedObject var m: Companion
  @Binding var selection: UUID?
  var body: some View {
    Picker("Project", selection: $selection) {
      Text("None").tag(nil as UUID?)
      ForEach(m.data.projects) { p in Text(p.name).tag(Optional(p.id)) }
    }
  }
}
struct Resources: View {
  @Binding var list: [ApplicationReference]
  var body: some View {
    ForEach(list) { ref in
      HStack {
        Text(ref.path).lineLimit(2)
        Spacer()
        if let i = list.firstIndex(of:ref), i > 0 {
          Button("Move up") { list.swapAt(i,i-1) }
        }
        Button("Remove") { list.removeAll { $0 == ref } }
      }
    }
    Button("Select apps, files or folders…") {
      let panel = NSOpenPanel()
      panel.canChooseDirectories = true
      panel.allowsMultipleSelection = true
      if panel.runModal() == .OK {
        for url in panel.urls {
          let ref = ApplicationReference(path: url.resolvingSymlinksInPath().path)
          if !list.contains(ref) { list.append(ref) }
        }
      }
    }
  }
}
