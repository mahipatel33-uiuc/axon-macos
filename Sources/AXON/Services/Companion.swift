import Combine
import SwiftUI

enum Panel {
  case agent, memoryCenter, settings, tasks, task, notes, note, focus, checkpoint, routines, routine, history, reminder,
    search, projects, atlas, access, timeline, preview, incubate
}
@MainActor final class Companion: ObservableObject {
  @Published private var memory: Memory
  var data: Memory {
    get { memory }
    set {
      var copy = newValue
      copy.reconcile()
      if copy.graph.privateProjects != memory.graph.privateProjects
        || copy.graph.scopes != memory.graph.scopes
        || !copy.preferences.personalize && memory.preferences.personalize
      {
        workspace = nil
        previewResources = []
        strategyFeedback = nil
        suggestion = nil
        newNode = nil
      }
      if copy.selected != memory.selected || !copy.graph.allows(copy.current?.project)
        || !copy.graph.suggestions
      {
        suggestion = nil
        recoveryAt = nil
        strategyFeedback = nil
      }
      if let id = workerID,
        !copy.graph.jobs.contains(where: { $0.id == id && $0.state == .running })
      {
        worker?.cancel()
        worker = nil
        workerID = nil
      }
      if copy.graph.privateProjects != memory.graph.privateProjects || copy.graph.scopes != memory.graph.scopes || copy.tasks.count<memory.tasks.count {undoSchedule=nil}
      revision += 1
      memory = copy
      persist()
    }
  }
  @Published var temporary=false {didSet{conversation=Conversation();pendingFact=nil;recentExchange=nil;exchangeID=UUID()}}
  var scenarioSeed=Scenario(),compareSeed=false
  var revision=0
  @Published var undoSchedule:ScheduleEdit?
  func applySchedule(_ edit:ScheduleEdit,reverse:Bool=false) -> Bool {
    guard !locked,let updated=edit.applying(data,reverse:reverse) else{return false}
    var copy=updated
    if !temporary && copy.preferences.retention>0 {copy.history.insert(.init(text:reverse ? "Schedule undone":"Schedule approved"),at:0)}
    copy.reconcile()
    do {
      try store.save(copy)
      let disk=try store.load()
      guard edit.applying(disk,reverse:!reverse) != nil else{throw CocoaError(.fileWriteUnknown)}
      revision += 1;memory=copy;undoSchedule=reverse ? nil:edit
      error=""
      return true
    } catch {
      do {try store.save(memory)}catch{locked=true}
      self.error="Schedule could not be verified. Check local storage."
      return false
    }
  }
  var pendingFact:PersonalFact?
  var conversation = Conversation()
  var modelAnswer:Task<Void,Never>?
  let voice = Voice()
  var timerAlert = TimerAlert()
  func spoken(_ text: String) -> String {
    guard !running, panel == nil, input.isEmpty, !noteMode else { return "Finish the current action first." }
    show(false)
    input = text
    submit()
    if input == text { input = "" }
    if !error.isEmpty { return error }
    return feedback.nonEmpty ?? (panel != nil ? "Review the open panel." : "Check AXON for details.")
  }
  weak var notebook:JournalSession?
  var openJournal: () -> Void = {}
  var worker: Task<String, Error>?
  var workerID: UUID?
  var reviewSource: UUID?
  func incubate(_ request: String, _ node: Node? = nil) {
    reviewSource = node?.id
    mapProject = node?.project ?? current?.project
    if let node { mapProject = node.project }
    mapRequest = request
    panel = .incubate
  }
  @Published var recoveryAt: Date?
  @Published var suggestion: String?
  @Published var strategyFeedback: String?
  @Published var workspace: WorkspaceOffer?
  @Published var previewResources = [ApplicationReference]()
  var selectedAt: Date?
  var previewAt: Date?
  @Published var mapProject: UUID?
  @Published var mapRequest = ""
  @Published var newNode: Node?
  func openMap(_ request: String = "map") {
    mapProject = current?.project
    mapRequest = request
    query = ""
    newNode = nil
    if request.hasPrefix("find ") { query = String(request.dropFirst(5)) }
    if request.hasPrefix("remember ") {
      newNode = Node(title: String(request.dropFirst(9)), project: mapProject)
    }
    if compact { show(false) }
    panel = .atlas
  }
  var suggestSteps = false
  @Published var todayOnly = false
  @Published var panel: Panel?
  @Published var compact = false
  @Published var simple = false
  @Published var noteMode = false
  @Published var running = false
  @Published var input = ""
  @Published var liveResult: LiveResult?
  @Published var answering = false
  @Published var feedback = "" {
    didSet { if feedback.isEmpty { answering = false } }
  }
  @Published var query = ""
  @Published var error = ""
  @Published var draft = WorkTask()
  @Published var note = QuickNote(text: "")
  @Published var routine = WorkspaceRoutine()
  @Published var context = SavedWorkspace()
  @Published var reminder = Reminder(title: "", due: Date().addingTimeInterval(3600))
  @Published var noteProject: UUID?
  @Published var minutes = 25
  @Published var now = Date()
  let store: LocalStore
  let requestFocus = PassthroughSubject<Void, Never>()
  var show: (Bool) -> Void = { _ in }, dismiss: () -> Void = {}, configure: () -> Void = {}
  var shortcut: (Int) -> Bool = { _ in false }
  var workflow = Workflow()
  var locked = false
  var lastCleanup = Date()
  init(store: LocalStore = LocalStore()) {
    self.store = store
    do {
      var d = try store.load()
      d.prune(Date())
      d.reconcile()
      memory = d
    } catch {
      memory = Memory()
      locked = true
      self.error =
        "Memory could not be read. Saving is disabled to protect the original file. "
        + error.localizedDescription
    }
  }
  func persist() {
    guard !locked else { return }
    do {
      try store.save(data)
      self.error = ""
    } catch { self.error = "Changes aren’t saved. " + error.localizedDescription }
  }
  var current: WorkTask? { data.current }
  var initials: String {
    String(data.profile.name.split(separator: " ").prefix(2).compactMap { $0.first }).uppercased()
      .nonEmpty ?? "A"
  }
  var greeting: String {
    let h = Calendar.current.component(.hour, from: now)
    let period = h < 12 ? "morning" : h < 18 ? "afternoon" : "evening"
    return "Good " + period + (data.profile.name.trim.nonEmpty.map { ", " + $0 } ?? "") + "."
  }
  var next: String {
    current?.saved?.next.nonEmpty ?? current?.steps.first(where: { !$0.done })?.title
      ?? (simple
        ? "Choose just one thing to try for five minutes."
        : current == nil
          ? "Add a task or start a focus session." : "Choose a first step when you’re ready.")
  }
  var isRunning: Bool { data.active?.start != nil }
  var timeLabel: String {
    guard let f = data.active else { return "\(simple ? 5:data.preferences.minutes) min" }
    let s = Int(ceil(f.length - f.worked(now)))
    return String(format: "%@%02d:%02d", isRunning ? "" : "Paused · ", s / 60, s % 60)
  }
  var primaryTitle: String {
    isRunning
      ? "Pause"
      : simple
        ? "Start 5 minutes"
        : data.active != nil ? "Resume work" : current == nil ? "Add task" : "Start focus"
  }
  func primary() {
    if recoveryAt != nil {
      resumeRecovery()
      return
    }
    if isRunning {
      pause()
    } else if simple {
      start(5)
    } else if data.active != nil {
      resume()
    } else if current == nil {
      edit(nil)
    } else {
      focusOptions()
    }
  }
  func tell(_ text: String, answer:Bool = false) {
    liveResult = nil
    feedback = text
    answering = answer
    NSAccessibility.post(
      element: NSApp as Any, notification: .announcementRequested,
      userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
  }
  func log(_ text: String) {
    if !temporary && data.preferences.retention > 0 { data.history.insert(.init(text: text), at: 0) }
    tell(text)
  }
  var calendarDue = Date.distantPast
  @Published var calendarStatus = ""
  func tick(_ date: Date) {
    if date >= calendarDue && data.graph.refreshCalendar == true && !locked {
      calendarDue = date.addingTimeInterval(60)
      refreshEvents()
    }
    if recentExchange != nil && date.timeIntervalSince(exchangeDate) >= 180 { recentExchange = nil }
    conversation.purge(date)
    if panel == nil || panel == .reminder || panel == .focus || panel == .tasks { now = date }
    runQueue()
    if date.timeIntervalSince(lastCleanup) > 60 {
      var copy = data
      copy.prune(date)
      lastCleanup = date
      if copy.sessions.count != data.sessions.count || copy.history.count != data.history.count
        || copy.commands.count != data.commands.count
        || copy.graph.events.count != data.graph.events.count
        || copy.graph.moments.count != data.graph.moments.count
      {
        data = copy
      }
    }
    if let f = data.active, f.worked(date) >= f.length {
      data.finish(date, completed: true)
      timerAlert.ring()
      log("Focus session finished.")
      if !NSApp.isActive { NSApp.requestUserAttention(.informationalRequest) }
    }
    if panel == nil,
      let i = data.reminders.firstIndex(where: { $0.due <= date && $0.presented != true })
    {
      data.reminders[i].presented = true
      reminder = data.reminders[i]
      show(false)
      panel = .reminder
    }
  }
  func notify(_ message: String) {
    let a = NSAlert()
    a.messageText = message
    a.runModal()
  }
  func confirm(_ message: String, _ action: String) -> Bool {
    let a = NSAlert()
    a.messageText = message
    a.addButton(withTitle: "Cancel")
    a.addButton(withTitle: action)
    return a.runModal() == .alertSecondButtonReturn
  }
  func normal() {
    recoveryAt = nil
    suggestion = nil
    strategyFeedback = nil
    simple = false
    noteMode = false
    feedback = ""
    requestFocus.send()
  }
  func simplify() {
    normal()
    observe("simplify")
    simple = true
    show(false)
  }
  func beginNote() {
    noteMode = true
    noteProject = current?.project
    requestFocus.send()
  }
  func edit(_ item: WorkTask?) {
    suggestSteps = false
    draft = item ?? WorkTask()
    panel = .task
  }
  func focusOptions(_ n: Int? = nil) {
    minutes = min(240,max(1,n ?? current?.estimate ?? data.preferences.minutes))
    panel = .focus
  }
  func start(_ n: Int) {
    guard (1...240).contains(n) else { return }
    if data.active != nil && !confirm("Stop the existing session and start a new one?", "Replace") {
      return
    }
    let date = Date()
    var d = data
    timerAlert.stop()
    d.finish(date, completed: false)
    d.active = FocusSession(
      task: d.selected, category: d.current?.category ?? "", length: Double(n * 60), start: date, began: date)
    data = d
    panel = nil
    if let slot=current?.blocks?.min(by:{abs($0.start.timeIntervalSince(date))<abs($1.start.timeIntervalSince(date))}),Calendar.current.isDate(slot.start,inSameDayAs:date){
      observe("startDelay",value:date.timeIntervalSince(slot.start)/60)
    }
    observe("start", value: selectedAt.map { Date().timeIntervalSince($0) } ?? 0)
    selectedAt = nil
    suggestion = nil
    log("Started \(n) minutes of focus.")
  }
  func pause() {
    guard isRunning else {
      tell("There’s no running session.")
      return
    }
    observe("paused")
    data.active?.pause(Date())
    capture()
    log("Paused. Your time is saved.")
    if data.preferences.askOnPause && current != nil { checkpoint() }
  }
  func checkpoint() {
    guard let task = current else {
      tell("Choose a task before saving progress.")
      return
    }
    context = task.saved ?? SavedWorkspace()
    panel = .checkpoint
  }
  func resume() {
    if isRunning {
      tell("Focus is already running.")
    } else if data.active != nil {
      observe("resume")
      data.active?.start = Date()
      log("Resumed focus.")
    } else if current != nil {
      focusOptions()
    } else {
      todayOnly = false
      panel = .tasks
    }
  }
  func stop() {
    guard data.active != nil else {
      tell("No active session.")
      return
    }
    data.finish(Date(), completed: false)
    panel = nil
    log("Session stopped.")
  }
  func complete() {
    guard var item = current else {
      tell("Choose a task first.")
      return
    }
    var d = data
    observe("completed")
    capture()
    d = data
    d.finish(Date(), completed: true)
    item = d.current ?? item
    item.done = true
    d.saveTask(item, at: Date())
    d.selected = nil
    data = d
    log("Task completed.")
    let matches = data.routines.filter { $0.trigger == item.id }
    if let first = matches.first { run(first) }
  }
  func presentLive(_ result:LiveResult) {
    tell(result.text,answer:true)
    liveResult = result
  }
  func answerOnline(_ request:LiveRequest) {
    tell("Checking live sources…",answer:true)
    modelAnswer = Task { [weak self] in
      let result = await LiveAnswers.resolve(request)
      guard !Task.isCancelled else { return }
      self?.presentLive(result)
    }
  }
  var exchangeID = UUID()
  @Published var recentExchange:String?
  var exchangeDate = Date.distantPast
  func contextForAnswer() -> String? {
    guard !temporary, Date().timeIntervalSince(exchangeDate) < 180 else {return nil}
    return recentExchange
  }
  func recordAnswer(_ question:String,_ answer:String,_ id:UUID) {
    guard !temporary, id == exchangeID, UserDefaults.standard.bool(forKey:"localFollowContext") else {return}
    recentExchange = "Q · " + question.prefix(500) + "\nA · " + answer.prefix(900)
    exchangeDate = Date()
  }
  func answerLocally(_ text:String) {
    let id = exchangeID
    tell("Waiting for local model…",answer:true)
    modelAnswer = Task { [weak self] in
      let (answer,live) = await WebFallback.answer(text,spoken:false,prior:self?.contextForAnswer()) {
        self?.tell("Checking live sources…",answer:true)
      }
      guard !Task.isCancelled else { return }
      if let live { self?.presentLive(live) }
      else { self?.recordAnswer(text,answer,id); self?.tell("Local AI · " + answer,answer:true) }
    }
  }
  func submit() {
    let text = input.trim
    if noteMode {
      guard !text.isEmpty else {
        tell("What would you like to save?")
        return
      }
      data.notes.insert(.init(text: text, project: noteProject), at: 0)
      input = ""
      normal()
      log("Note saved.")
      return
    }
    guard !running else { tell("Finish or cancel the current workflow first."); return }
    modelAnswer?.cancel()
    modelAnswer = nil
    let plan = temporary ? CommandPlan().steps(text) : conversation.resolve(text,task:data.selected)
    let phrase = text.trim.trimmingCharacters(in:CharacterSet(charactersIn:".?!"))
    if plan == [.unsupported], let routine = data.routines.first(where: { $0.name.caseInsensitiveCompare(phrase) == .orderedSame }) {
      input = ""
      run(routine)
      return
    }
    if plan.count > 1 {
      input = ""
      guard confirm("Review these steps in order\n" + text, "Continue") else { tell("Plan cancelled."); return }
      advance(plan,results:[])
      return
    }
    dispatch(plan[0],text)
  }
  func advance(_ plan:[Intent],results:[String]) {
    guard let step = plan.first else { tell(results.joined(separator:" · ")); return }
    let rest = Array(plan.dropFirst())
    func nextStep() { advance(rest,results:results+[feedback]) }
    if ActionRegistry.rule(step).requiresResourceCheck {
      switch step {
      case .open(let name):
        guard let url = Access.resolve(name) else { tell("Application not found. Remaining steps stopped."); return }
        execute([.init(path:url.path)],id:UUID(),ask:true,success:nextStep)
      case .restore:
        guard let refs = current?.saved?.resources, !refs.isEmpty else { tell("No saved workspace. Remaining steps stopped."); return }
        execute(refs,id:UUID(),ask:true,success:nextStep)
      case .workspace(let name):
        guard let r = data.routines.first(where:{$0.name.caseInsensitiveCompare(name) == .orderedSame}) else {
          tell("No matching routine. Remaining steps stopped."); return
        }
        execute(r.resources,id:r.id,ask:r.confirm,routine:r,success:nextStep)
      default: return
      }
    } else {
      switch step {
      case .context("recap"):
        guard current != nil, data.graph.allows(current?.project) else { tell("Choose a nonprivate task first."); return }
        tell(recap)
      case .focus(let minutes):
        guard let minutes else { return }
        let before = data.active?.id
        start(minutes)
        guard data.active?.id != before, error.isEmpty else { tell(error.nonEmpty ?? "Focus unchanged. Plan stopped."); return }
      default: tell("Unsupported step. Plan stopped."); return
      }
      nextStep()
    }
  }
  var recap:String {
    guard let t = current, data.graph.allows(t.project) else { return "Choose a nonprivate task to review." }
    return [t.title, t.saved?.last ?? "", next].filter{ !$0.isEmpty }.joined(separator:" · ")
  }
  func dispatch(_ intent:Intent,_ text:String) {
    if case .context(let name)=intent,name.hasPrefix("agent "){input="";feedback="";handleAgent(String(name.dropFirst(6)));return}
    if !temporary && intent != .journal && !text.isEmpty && data.preferences.retention > 0 {
      data.commands.insert(
        .init(text: ActionRegistry.rule(intent).id), at: 0)
    }
    input = ""
    feedback = ""
    switch intent {
    case .fact(let answer):
      if QuestionLanguage.studyAnswer(text) != nil { recordAnswer(text,answer,exchangeID) }
      tell(answer,answer:true)
    case .askModel(let question):
      if UserDefaults.standard.bool(forKey:"localVoiceAnswers"),
         FileManager.default.isExecutableFile(atPath:LocalAnswers.binary.path),
         UserDefaults.standard.string(forKey:"reasoningModel")?.trim.nonEmpty == nil {
        answerLocally(question)
        return
      }
      let model = UserDefaults.standard.string(forKey:"reasoningModel")?.trim ?? ""
      guard !model.isEmpty else { tell("Choose an installed local model in Profile → Voice and startup."); return }
      guard confirm("Send just this question to the local Ollama process?\n" + question,"Ask") else { tell("Cancelled."); return }
      tell("Waiting for local model…",answer:true)
      modelAnswer = Task { [weak self] in
        do {
          let response = try await LocalJournalModel().reason(question,model:model)
          guard !Task.isCancelled else { return }
          self?.tell("Local model · unverified · " + response,answer:true)
        } catch {
          if !Task.isCancelled { self?.tell("No local model response. Check Ollama and the model name.") }
        }
      }
    case .journal: openJournal()
    case .review(let q): incubate(q)
    case .context(let key): contextCommand(key)
    case .map(let request): openMap(request)
    case .task(let title):
      if title.isEmpty {
        edit(nil)
      } else {
        data.saveTask(WorkTask(title: title), at: Date())
        log("Task saved.")
      }
    case .note(let body):
      if body.isEmpty {
        beginNote()
      } else {
        data.notes.insert(.init(text: body, project: current?.project), at: 0)
        log("Note saved.")
      }
    case .remind(let title):
      reminder = Reminder(title: title, due: Date().addingTimeInterval(3600))
      panel = .reminder
    case .open(let name): launch(name)
    case .workspace(let name):
      if let r = data.routines.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }
      ) {
        run(r)
      } else {
        tell("No matching workspace. Manage routines in your profile.")
      }
    case .search(let q):
      query = q
      panel = .search
    case .focus(let n): if let n { start(n) } else { focusOptions() }
    case .duration(let n):
      data.preferences.minutes = n
      log("Default focus is now \(n) minutes.")
    case .pause: pause()
    case .resume: resume()
    case .stop: stop()
    case .complete: complete()
    case .save: checkpoint()
    case .simple: simplify()
    case .tasks:
      todayOnly = false
      panel = .tasks
    case .today:
      todayOnly = true
      panel = .tasks
    case .notes: panel = .notes
    case .restore: restore()
    case .normal: normal()
    case .help:
      tell(
        "Try journal, task …, focus 25, note …, thought map, remember …, timeline, refocus, predict workspace, review idea, incubate or open …"
      )
    case .clarify(let q): tell(q)
    case .unsupported:
      if let request = LiveRequest.parse(text) {
        answerOnline(request)
        return
      }
      if UserDefaults.standard.bool(forKey:"localVoiceAnswers") ||
          (WebFallback.enabled && WebFallback.eligible(text)) {
        answerLocally(text)
        return
      }
      tell("I don’t recognize that command. Type help for examples.")
      input = text
    }
  }
}
extension String { var nonEmpty: String? { trim.isEmpty ? nil : self } }
