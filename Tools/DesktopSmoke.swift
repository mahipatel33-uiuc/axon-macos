// Compiled with the application sources by smoke.sh. Uses an isolated, temporary store.
import SwiftUI

@main @MainActor struct DesktopSmoke {
  static func main() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let delegate = Desktop(store: LocalStore(dir))
    app.delegate = delegate
    Task { @MainActor in
      defer { try? FileManager.default.removeItem(at: dir) }
      let m = delegate.model
      func settle() async {
        try? await Task.sleep(for: .milliseconds(640))
      }
      @MainActor func capture(_ name: String) {
        let host = delegate.window.contentView!
        host.layoutSubtreeIfNeeded()
        let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        host.cacheDisplay(in: host.bounds, to: rep)
        try! rep.representation(using: .png, properties: [:])!.write(
          to: URL(fileURLWithPath: ".build/" + name + ".png"))
      }
      await settle()
      precondition(delegate.window.isVisible && delegate.status.button?.image != nil)
      precondition(!m.voice.enabled && !m.voice.monitoring)
      if CommandLine.arguments.contains("--mic-switch") {
        let prefs = UserDefaults.standard
        let item = delegate.status.menu!.items.first!
        precondition(item.title == "Turn Microphone Off")
        m.voice.enabled = true
        m.voice.monitoring = true
        let token = m.voice.gate.begin()
        prefs.set(true,forKey:"continuousHeyAxon")
        delegate.status.menu!.performActionForItem(at:0)
        precondition(m.voice.muted && !m.voice.monitoring && m.voice.enabled)
        precondition(m.voice.gate.id != token && prefs.bool(forKey:"continuousHeyAxon"))
        precondition(item.title == "Turn Microphone On" && delegate.status.button?.title == " OFF")
        precondition(Voice().muted)
        m.voice.start()
        m.voice.refresh()
        precondition(!m.voice.monitoring && m.voice.gate.phase == .idle)
        m.voice.allowed = { false }
        delegate.status.menu!.performActionForItem(at:0)
        precondition(!m.voice.muted && m.voice.enabled && item.title == "Turn Microphone Off")
        prefs.set(true,forKey:"micOnlyInAXON")
        let activeToken = m.voice.gate.begin()
        delegate.applicationDidResignActive(Notification(name:NSApplication.didResignActiveNotification))
        precondition(m.voice.gate.id != activeToken && !m.voice.muted)
        prefs.removeObject(forKey:"micOnlyInAXON")
        prefs.removeObject(forKey:"continuousHeyAxon")
        m.voice.enabled = false
        print("Menu mute, restoration, saved mode and foreground pause passed")
      }
      // This harness uses supplied transcripts only, even if its controls are clicked.
      m.voice.allowed = { false }
      delegate.setupVoice()
      await settle()
      precondition(m.voice.panel.isVisible && m.voice.setupVisible && !m.voice.monitoring && !m.voice.enabled)
      m.voice.cancel()
      precondition(!m.voice.setupVisible && !m.voice.directReplies)
      precondition(m.spoken("What time is it?").hasPrefix("It’s "))
      precondition(m.spoken("Hey AXON, what day is it today?").hasPrefix("Today is "))
      m.input = "What is the current date and time?"
      m.submit()
      precondition(m.input.isEmpty && m.feedback.hasPrefix("It’s "))
      if CommandLine.arguments.contains("--live") {
        UserDefaults.standard.register(defaults:["livePublicAnswers":true])
        m.input = "What's the weather in Chicago?"
        m.submit()
        await m.modelAnswer?.value
        precondition(m.liveResult?.source == "Open-Meteo" && m.feedback.contains("Chicago"))
        m.input = "100 USD to EUR"
        m.submit()
        await m.modelAnswer?.value
        precondition(m.liveResult?.source == "Frankfurter" && m.feedback.contains("EUR"))
        m.input = "Latest news"
        m.submit()
        m.input = "What time is it?"
        m.submit()
        await settle()
        precondition(m.liveResult == nil && m.feedback.hasPrefix("It’s "))
        print("Live weather, exchange rates and cancellation passed")
      }
      if CommandLine.arguments.contains("--fallback") {
        UserDefaults.standard.register(defaults:["livePublicAnswers":true,"autoWebSearch":true,"localVoiceAnswers":true])
        m.input = "What is NASA's current Artemis program?"
        m.submit()
        await m.modelAnswer?.value
        print("Automatic search",m.liveResult?.source ?? "none",m.feedback.prefix(150))
        guard let result = m.liveResult, !result.hits.isEmpty, m.feedback.lowercased().contains("artemis") else {
          LocalAnswers.shared.stop()
          exit(8)
        }
        m.input = "What day is it?"
        m.submit()
        precondition(m.liveResult == nil && m.feedback.hasPrefix("Today is"))
        print("Local answer after web search passed")
      }
      if CommandLine.arguments.contains("--conversation") {
        // This fixture has no microphone authorization. Suspend the real input watchdog while injecting transcripts.
        delegate.timer?.fireDate = .distantFuture
        defer { delegate.timer?.fireDate = Date() }
        let prefs = UserDefaults.standard
        prefs.register(defaults:["localVoiceAnswers":true,"voiceConversation":true])
        m.voice.allowed = {true}
        await m.voice.simulateTurn("What is an action potential?",follow:false)
        precondition(m.voice.simulatedContext?.contains("sodium") == true)
        await m.voice.simulateTurn("Which two ions did you just mention?",follow:true)
        let reply = m.voice.simulatedReply.lowercased()
        print("Contextual reply",reply.prefix(200))
        precondition(reply.contains("sodium") && reply.contains("potassium"))
        await m.voice.simulateTurn("Which one flows out?",follow:true)
        print("Third turn",m.voice.simulatedReply.prefix(200))
        precondition(m.voice.simulatedReply.lowercased().contains("potassium"))
        await m.voice.simulateTurn("That’s all.",follow:true)
        precondition(m.voice.simulatedContext == nil && m.voice.simulatedReply.isEmpty)
        await m.voice.simulateTurn("What is a neuron?",follow:false)
        await m.voice.simulateTurn("Open Safari",follow:true)
        precondition(m.voice.simulatedContext == nil && m.voice.simulatedReply.contains("Hey AXON"))
        await m.voice.simulateTurn("What is a neuron?",follow:false)
        m.voice.muted = true
        precondition(m.voice.simulatedContext == nil)
        m.voice.muted = false
        m.voice.allowed = {false}
        print("Conversation, boundary, stop and mute passed")
      }
      if CommandLine.arguments.contains("--study") {
        UserDefaults.standard.register(defaults:["localVoiceAnswers":true,"localFollowContext":true])
        m.input = "What is a action potential"
        m.submit()
        precondition(m.feedback.contains("sodium"))
        m.voice.allowed = {true}
        await m.voice.simulateQuestion("What is a action potential")
        precondition(m.voice.simulatedReply == m.feedback)
        await m.voice.simulateQuestion("What happens to the voltage when sodium enters this neuron?")
        print("Spoken study follow-up",m.voice.simulatedReply.prefix(250))
        precondition(m.voice.simulatedReply.lowercased().contains("depolar") || m.voice.simulatedReply.lowercased().contains("positive") || m.voice.simulatedReply.lowercased().contains("increase"))
        await m.voice.simulateQuestion("What is the capital of Italy?")
        precondition(m.voice.simulatedReply.lowercased().contains("rome"))
        m.voice.allowed = {false}
        print("Typed and spoken study questions, follow-up and general voice answer passed")
      }
      if CommandLine.arguments.contains("--questions") {
        UserDefaults.standard.register(defaults:["localVoiceAnswers":true])
        m.input = "What is the capital of France?"
        m.submit()
        await m.modelAnswer?.value
        if !m.feedback.lowercased().contains("paris") {
          print("Question result",m.feedback.prefix(130),"model task",m.modelAnswer != nil,"cancelled",m.modelAnswer?.isCancelled == true)
          LocalAnswers.shared.stop()
          exit(7)
        }
        print("Typed general answer retrieved from Gemma")
        m.feedback = ""
      }
      print("Guided wake setup, safe cancellation and spoken time routing passed")
      m.voice.report("No microphone used in this test.")
      await settle()
      precondition(m.voice.panel.isVisible)
      m.voice.cancel()
      precondition(!m.voice.panel.isVisible && m.voice.transcript.isEmpty)
      let reply = m.spoken("Note spoken command routing")
      precondition(reply == "Note saved." && m.data.notes.first?.text == "spoken command routing")
      m.data.notes.removeFirst()
      m.input = "unsent"
      precondition(m.spoken("focus 5").contains("Finish") && m.input == "unsent")
      m.input = ""
      print("Voice panel, command handoff and draft preservation passed")
      var alerts = 0
      let alertPrefs = UserDefaults(suiteName:UUID().uuidString)!
      m.timerAlert = TimerAlert(defaults:alertPrefs) { _,_ in alerts += 1 }
      let start = Date()
      m.data.active = FocusSession(category:"",length:60,start:start)
      m.tick(start.addingTimeInterval(59))
      precondition(alerts == 0)
      m.tick(start.addingTimeInterval(60))
      m.tick(start.addingTimeInterval(61))
      precondition(alerts == 1 && m.data.active == nil)
      m.timerAlert.stop()
      m.feedback = ""
      print("Focus expiry dispatch passed")
      capture("expanded")
      print("Expanded window and status item ready")
      delegate.toggle()
      await settle()
      precondition(m.compact && delegate.window.isVisible)
      capture("compact")
      delegate.expand()
      await settle()
      precondition(delegate.window.firstResponder is NSTextView)
      let field = delegate.window.firstResponder as! NSTextView
      field.insertText("task Check the desktop layout", replacementRange: field.selectedRange())
      delegate.window.sendEvent(
        NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime,
          windowNumber: delegate.window.windowNumber, context: nil, characters: "\r",
          charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)!)
      await settle()
      precondition(m.current?.title == "Check the desktop layout")
      print("Keyboard submission passed")
      if CommandLine.arguments.contains("--tasks") {
        let original = m.data
        var d = m.data
        let p = Project(name:"Studio")
        d.projects.append(p)
        var t = WorkTask.parse("Finish biology homework tomorrow, high priority, 45 minutes.",now:Date())
        t.category = "Academic"; t.steps = [TaskStep(title:"Read notes",done:true),TaskStep(title:"Write summary")]
        t.project = p.id; t.difficulty = "Moderate"; t.deadline = t.planned
        d.saveTask(t,at:Date())
        d.saveTask(WorkTask(title:"Review the sprint outline",category:"Work",estimate:25,planned:Date(),priority:1),at:Date())
        m.data = d
        m.panel = .tasks
        await settle()
        @MainActor func sheetShot(_ name:String) {
          let host = delegate.window.attachedSheet!.contentView!
          host.layoutSubtreeIfNeeded()
          let rep = host.bitmapImageRepForCachingDisplay(in:host.bounds)!
          host.cacheDisplay(in:host.bounds,to:rep)
          try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/"+name+".png"))
          print(name,host.bounds.size)
        }
        sheetShot("board")
        m.edit(t)
        await settle()
        sheetShot("board-detail")
        precondition(delegate.window.attachedSheet!.frame.width > 980 || delegate.window.frame.width < 700 || delegate.window.screen!.visibleFrame.width < 1040)
        m.edit(nil)
        m.draft.title = "Keyboard-only capture"
        await settle()
        let sheet = delegate.window.attachedSheet!
        let saveKey = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.command,timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:sheet.windowNumber,context:nil,characters:"s",charactersIgnoringModifiers:"s",isARepeat:false,keyCode:1)!
        if sheet.performKeyEquivalent(with:saveKey) {
          await settle()
          precondition(m.data.tasks.last?.title == "Keyboard-only capture" && m.panel == .tasks)
          print("Keyboard task save passed")
        } else { print("Save shortcut unavailable to simulated event") }
        m.edit(t)
        await settle()
        delegate.window.attachedSheet!.setContentSize(NSSize(width:510,height:520))
        await settle()
        sheetShot("board-small")
        m.panel = nil
        await settle()
        if CommandLine.arguments.contains("--engine") {
          let before=m.data.tasks.map(\.planned)
          m.input="Hey AXON, organize my week, identify my upcoming deadlines, and prepare a study schedule."
          m.submit()
          await settle()
          precondition(m.panel == .agent && m.data.tasks.map(\.planned)==before)
          sheetShot("cognitive-agent")
          m.panel=nil
          await settle()
          let ctx=m.context(Date())
          let schedule=ctx.plan(Scenario(days:7,pause:5))
          let edit=ScheduleEdit(m.data,schedule,approved:true)!
          precondition(m.applySchedule(edit))
          let persisted=try! m.store.load()
          precondition(persisted.tasks.contains{!($0.blocks ?? []).isEmpty})
          precondition(m.applySchedule(edit,reverse:true) && m.data.tasks.map(\.planned)==before)
          m.input="Remember that I have research lab every Wednesday."
          m.submit()
          await settle()
          precondition(m.panel == .memoryCenter && m.data.personal==nil)
          sheetShot("cognitive-memory")
          m.panel=nil
          await settle()
          m.simplify()
          await settle()
          capture("cognitive-small")
          m.normal()
          m.openAgent()
          m.panel=nil
          await settle()
          precondition(m.data.tasks.map(\.planned)==before)
          print("Engine previews, verified disk approval, undo and opt-in passed")
        }
        m.focusOn(t); precondition(m.current?.id == t.id && m.isRunning)
        m.stop()
        m.data = original
        m.feedback = ""
        print("Tasks desktop test passed")
      }
      m.input = "focus 25"
      m.submit()
      await settle()
      precondition(m.isRunning)
      delegate.hideWindow()
      await settle()
      precondition(!delegate.window.isVisible && m.isRunning)
      delegate.expand()
      await settle()
      m.pause()
      await settle()
      precondition(delegate.window.attachedSheet != nil && !m.isRunning)
      m.panel = nil
      await settle()
      m.resume()
      await settle()
      precondition(m.isRunning && delegate.window.attachedSheet == nil)
      m.input = "note Keep this thought"
      m.submit()
      precondition(try! m.store.load().notes.first?.text == "Keep this thought")
      m.simplify()
      await settle()
      capture("simple")
      m.normal()
      m.panel = .settings
      await settle()
      m.panel = .routines
      await settle()
      precondition(delegate.window.attachedSheet != nil)
      m.panel = nil
      await settle()
      m.complete()
      precondition(m.data.tasks.first?.done == true)
      let fresh = Companion(store: LocalStore(dir))
      precondition(fresh.data.tasks.first?.done == true && fresh.data.notes.count == 1)
      m.input = "open Safari"
      m.submit()
      precondition(!m.running && m.feedback.contains("off"))
      m.data.reminders = [Reminder(title: "Review", due: Date.distantPast)]
      m.tick(Date())
      await settle()
      precondition(m.panel == .reminder)
      m.panel = nil
      await settle()
      m.tick(Date())
      precondition(m.panel == nil)
      let ref = ApplicationReference(path: dir.path)
      m.data.preferences.allowFiles = true
      m.execute([ref], id: UUID(), ask: false)
      precondition(m.running)
      m.cancel()
      await settle()
      precondition(!m.running && m.feedback.contains("Cancelled"))
      if CommandLine.arguments.contains("--phase2") {
        let one = Node(title: "Attention and reading", text: "How does a reading break help?")
        let two = Node(
          title: "Reading and attention recovery", text: "How does a reading break help?")
        m.data.graph.put(one)
        m.data.graph.put(two)
        m.data.graph.link(
          Edge(
            from: one.id, to: two.id, type: .concept, evidence: "Test", strength: 1, confirmed: true
          ))
        m.input = "Show my thought map."
        m.submit()
        await settle()
        precondition(m.panel == .atlas && delegate.window.attachedSheet != nil)
        @MainActor func captureSheet(_ name: String) {
          let host = delegate.window.attachedSheet!.contentView!
          host.layoutSubtreeIfNeeded()
          let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
          host.cacheDisplay(in: host.bounds, to: rep)
          try! rep.representation(using: .png, properties: [:])!.write(
            to: URL(fileURLWithPath: ".build/" + name + ".png"))
        }
        captureSheet("atlas")
        m.panel = .access
        await settle()
        captureSheet("sources")
        m.panel = nil
        await settle()
        m.input = "remember A new idea"
        m.submit()
        await settle()
        precondition(m.newNode?.title == "A new idea")
        captureSheet("newidea")
        m.panel = nil
        await settle()
        m.data.saveTask(
          WorkTask(title: "Draft plan", saved: SavedWorkspace(last: "Outline", next: "Test")),
          at: Date())
        m.input = "Snapshot"
        m.submit()
        m.input = "Timeline"
        m.submit()
        await settle()
        precondition(m.panel == .timeline && m.data.graph.moments.first?.next == "Test")
        captureSheet("timeline")
        m.panel = nil
        await settle()
        m.input = "Refocus"
        m.submit()
        await settle()
        precondition(m.recoveryAt != nil)
        m.normal()
        m.input = "Evaluate this idea as an engineer and psychologist"
        m.submit()
        await settle()
        precondition(m.panel == .incubate)
        captureSheet("incubate")
        let job = Assignment(
          objective: "Find shared terms", sources: [one.id, two.id],
          tools: ["Questions", "Connections"], perspectives: [],
          deadline: Date().addingTimeInterval(30), budget: 1000)
        m.data.graph.jobs = [job]
        m.runQueue()
        if ProcessInfo.processInfo.isLowPowerModeEnabled
          && ProcessInfo.processInfo.thermalState.rawValue < 2
        {
          precondition(m.data.graph.jobs.first?.state == .queued)
          m.shortReview(job.id)
        }
        for _ in 0..<8 where m.worker != nil { await settle() }
        if ProcessInfo.processInfo.thermalState.rawValue < 2 {
          precondition(m.data.graph.jobs.first?.brief.contains("2 mentions") == true)
          print("Incubation completed")
        }
        m.data.graph.remove([one.id])
        precondition(m.data.graph.jobs.isEmpty && m.data.graph.edges.isEmpty)
        m.panel = nil
        await settle()
        print("Phase 2 sheets and cleanup passed")
      }
      if CommandLine.arguments.contains("--journal") {
        let current = m.data.selected
        let before = m.data.commands.count
        m.input = "open journal"
        m.submit()
        await settle()
        let book = delegate.journal
        let j = book.session
        @MainActor func photo(_ name: String) {
          let host = book.window.contentView!
          host.layoutSubtreeIfNeeded()
          let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
          host.cacheDisplay(in: host.bounds, to: rep)
          try! rep.representation(using: .png, properties: [:])!.write(
            to: URL(fileURLWithPath: ".build/j-" + name + ".png"))
        }
        precondition(book.window.isVisible && m.data.commands.count == before)
        photo("cover")
        j.begin()
        await settle()
        photo("auth")
        try! j.create("temporary test credential")
        let first = j.currentID!
        try! j.change(first) {
          $0.title = "Room to think"
          $0.mood = "Calm"
          $0.body =
            "I took a different route to the library this morning. The river was quiet, and I found myself slowing down.\n\nI want to make more time for drawing, but I also need to finish the essay. What could I put down for now?"
          $0.tags = "morning, sketchbook"
          $0.bookmark = true
        }
        let second = try! j.add()
        try! j.change(second) {
          $0.title = "An afternoon idea"
          $0.body =
            "I realized I could bring the small sketchbook with me. Just ten minutes outside, before the walk home."
        }
        await settle()
        photo("spread")
        @MainActor func findWriter(_ view: NSView) -> NSTextView? {
          if let v = view as? NSTextView, v.string.contains("river was quiet") { return v }
          for child in view.subviews { if let match = findWriter(child) { return match } }
          return nil
        }
        if let text = findWriter(book.window.contentView!) {
          book.window.makeFirstResponder(text)
          text.setSelectedRange(NSRange(location: (text.string as NSString).length, length: 0))
          print(
            "Editor dimensions", text.bounds.width,
            text.enclosingScrollView?.contentSize.width ?? 0, text.textContainer?.size.width ?? 0,
            "editable", text.isEditable, "delegate", text.delegate != nil)
          text.insertText(
            " One small step.", replacementRange: NSRange(location: NSNotFound, length: 0))
          print(
            "Editor insert", text.string.hasSuffix("One small step."),
            j.entry(first)?.body.hasSuffix("One small step.") == true, "unlocked", j.unlocked,
            "save error", !j.warning.isEmpty)
          await settle()
          precondition(
            text.string.hasSuffix("One small step.")
              && j.entry(first)?.body.hasSuffix("One small step.") == true && j.warning.isEmpty)
          text.undoManager?.undo()
          await settle()
          precondition(
            !text.string.hasSuffix("One small step.")
              && j.entry(first)?.body.hasSuffix("One small step.") == false)
          text.undoManager?.redo()
          await settle()
          precondition(
            text.string.hasSuffix("One small step.")
              && j.entry(first)?.body.hasSuffix("One small step.") == true && j.warning.isEmpty)

          print("Native typing, undo and redo verified")
        } else {
          preconditionFailure("Missing editor")
        }
        j.enter(.reflection(first))
        if CommandLine.arguments.contains("--reflect") {
          await settle()
          photo("reflection-picker")
          let original=j.entry(first)?.body
          try! j.generateReflection(first,mode:.vent,authorized:true,provider:ReflectionTransport())
          await j.requestTask?.value
          precondition(j.draftReflection != nil && j.entry(first)?.body == original)
          await settle()
          photo("reflection-answer")
          print("Local AI annotation verified")
          j.draftReflection=nil
        }
        try! j.reflect(first, mode: .conflict, authorized: true)
        await settle()
        photo("conflict")
        j.returnFromInsert()
        try! j.protect(first, password: "temporary private fixture")
        await settle()
        photo("locked")
        precondition(j.entry(first) == nil && j.available().count == 1)
        try! j.reveal(first, password: "temporary private fixture")
        j.enter(.library)
        await settle()
        precondition(j.entry(first) == nil)
        if !j.unlocked { try! j.unlock("temporary test credential") }
        j.enter(.replay)
        await settle()
        photo("replay")
        if !j.unlocked { try! j.unlock("temporary test credential") }
        _ = try! j.add(experiment: true)
        await settle()
        photo("experiment")
        book.window.setContentSize(NSSize(width: 630, height: 620))
        await settle()
        photo("small")
        j.close()
        await settle()
        precondition(
          !j.unlocked && delegate.window.isVisible && m.data.selected == current
            && !book.window.isVisible)
        let encoded = try! JSONEncoder().encode(m.data)
        precondition(!String(decoding: encoded, as: UTF8.self).contains("sketchbook"))
        print("Integrated journal and assistant isolation passed")
      }
      if CommandLine.arguments.contains("--launch-bundle") {
        let url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
          .appendingPathComponent("AXON.app")
        let target = ApplicationReference(path: url.path)
        m.data.preferences.allowApps = true
        let routine = WorkspaceRoutine(
          name: "AXON launch test", resources: [target], confirm: false)
        m.data.routines = [routine]
        m.input = "run AXON launch test"
        m.submit()
        for _ in 0..<20 where m.running { await settle() }
        precondition(m.feedback == "Opened 1 item.")
        await settle()
        let apps = NSRunningApplication.runningApplications(
          withBundleIdentifier: "local.axon.companion")
        precondition(apps.contains { $0.isFinishedLaunching && $0.bundleURL?.path == url.path })
        print("NSWorkspace launch verified")
      }
      print("Desktop smoke passed")
      try? FileManager.default.removeItem(at: dir)
      app.terminate(nil)
    }
    withExtendedLifetime(delegate) { app.run() }
  }
}
