import SwiftUI
import Speech
import AVFoundation
import Carbon
import ServiceManagement

struct VoiceGate {
  enum Phase { case idle, asking, listening, finishing }
  private(set) var phase = Phase.idle
  private(set) var id = UUID()
  mutating func begin() -> UUID { id = UUID(); phase = .asking; return id }
  mutating func allow(_ token: UUID, microphone: Bool, speech: Bool, local: Bool) -> Bool {
    guard token == id, phase == .asking else { return false }
    guard microphone && speech && local else { cancel(); return false }
    phase = .listening
    return true
  }
  mutating func finish() {
    if phase == .asking { cancel() }
    if phase == .listening { phase = .finishing }
  }
  mutating func cancel() { phase = .idle; id = UUID() }
  mutating func accept(_ token: UUID, authorized: Bool) -> Bool {
    guard token == id, phase == .listening || phase == .finishing else { return false }
    cancel()
    return authorized
  }
}

final class TalkKey {
  static let choices = ["Off", "⌃ ⇧ Space", "⌥ ⇧ Space", "⌃ ⌥ V"]
  private var key: EventHotKeyRef?
  private var handler: EventHandlerRef?
  var changed: (Bool) -> Void = { _ in }
  init() {
    var types = [kEventHotKeyPressed,kEventHotKeyReleased].map {
      EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind: UInt32($0))
    }
    InstallEventHandler(GetApplicationEventTarget(), { next,event,ptr in
      var id = EventHotKeyID()
      guard let ptr, let event, GetEventParameter(event,EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr,
        id.signature == 0x41585643 else { return CallNextEventHandler(next,event) }
      Unmanaged<TalkKey>.fromOpaque(ptr).takeUnretainedValue().changed(GetEventKind(event) == UInt32(kEventHotKeyPressed))
      return noErr
    },2,&types,Unmanaged.passUnretained(self).toOpaque(),&handler)
  }
  func set(_ n: Int) -> Bool {
    guard Self.choices.indices.contains(n), handler != nil else { return false }
    var fresh: EventHotKeyRef?
    let mods = [0, controlKey | shiftKey, optionKey | shiftKey, controlKey | optionKey]
    if n != 0 && RegisterEventHotKey(UInt32(n == 3 ? kVK_ANSI_V : kVK_Space),UInt32(mods[n]),
      EventHotKeyID(signature:0x41585643,id:1),GetApplicationEventTarget(),0,&fresh) != noErr { return false }
    if let key { UnregisterEventHotKey(key) }
    key = fresh
    return true
  }
  deinit {
    if let key { UnregisterEventHotKey(key) }
    if let handler { RemoveEventHandler(handler) }
  }
}

@MainActor final class Voice: ObservableObject {
  @Published var status = "Ready"
  @Published var transcript = ""
  @Published var levels = Array(repeating: CGFloat(0), count: 32)
  @Published var gate = VoiceGate()
  @Published var muted = UserDefaults.standard.bool(forKey:"voiceMuted") {
    didSet {
      guard oldValue != muted else { return }
      defaults.set(muted,forKey:"voiceMuted")
      // Mute cancels capture and callbacks without changing the chosen wake mode.
      cancel()
      if muted { listeningState("off") }
      else {
        retryAfter = .distantPast
        if continuous && !authorized { enablePhrase() }
        else { refresh() }
      }
    }
  }
  @Published var shortcut = UserDefaults.standard.integer(forKey:"talkKey")
  let wakeStore = WakeStore()
  @Published var saved = false
  var availability = WakeAvailability()
  private var retryAfter = Date.distantPast
  @Published var enabled = false
  @Published var monitoring = false
  @Published var training = false
  @Published var detector = WakeWordDetector()
  var monitorID = UUID()
  var indicator: (Bool) -> Void = { _ in }
  @Published var setupVisible = false
  @Published var setupBusy = false
  private var guided = false
  private(set) var directReplies = false
  var handsFree = false
  var followUp = false
  var awaitingFollow = false
  private var nextTurn: Task<Void,Never>?
  private var thread = VoiceConversation()
  var allowConversation: () -> Bool = { true }
  private var conversationOn: Bool {
    defaults.bool(forKey:"voiceConversation") && allowConversation()
  }
  func stopConversation() {
    if awaitingFollow || followUp || thread.context != nil { cancel() }
  }
  private func scheduleTurn() {
    nextTurn?.cancel()
    awaitingFollow = true
    let id = gate.id
    nextTurn = Task { [weak self] in
      // Wait for actual playback, including long answers, then let the output tail fade.
      do { try await Task.sleep(for:.milliseconds(550)) } catch { return }
      while self?.speaker.isSpeaking == true {
        do { try await Task.sleep(for:.milliseconds(100)) } catch { return }
      }
      do { try await Task.sleep(for:.milliseconds(300)) } catch { return }
      guard let self, !Task.isCancelled, self.gate.id == id, self.awaitingFollow else { return }
      guard self.allowed(), self.authorized, self.availability.active, !self.muted,
            !self.speaker.isSpeaking, self.conversationOn else { self.cancel(); return }
      self.start(wake:self.handsFree,follow:true)
    }
  }
  lazy var key = TalkKey()
  let speaker = AVSpeechSynthesizer()
  private let playbackCheck = PlaybackCheck()
  @Published private(set) var continuous = false
  private var wakeSession = false
  private var renewal: Task<Void,Never>?
  private var failures = 0
  private func listeningState(_ state:String) {
    if defaults.string(forKey:"wakeHealth") != state { defaults.set(state,forKey:"wakeHealth") }
  }
  func enablePhrase() {
    cancel()
    guard !muted else { report("Unmute the microphone first."); return }
    continuous = true
    enabled = true
    directReplies = true
    defaults.set(false,forKey:"wakeAutomatic")
    defaults.set(true,forKey:"continuousHeyAxon")
    defaults.set(true,forKey:"voiceSpeak")
    retryAfter = .distantPast
    let id = gate.id
    Task {
      let mic = await AVCaptureDevice.requestAccess(for:.audio)
      guard gate.id == id, continuous else { return }
      let speech = mic ? await withCheckedContinuation { continuation in
        SFSpeechRecognizer.requestAuthorization { continuation.resume(returning:$0 == .authorized) }
      } : false
      guard gate.id == id, continuous else { return }
      defaults.set(mic && speech,forKey:"wakeAccessReady")
      guard mic && speech else {
        listeningState(mic ? "speech permission required" : "microphone permission required")
        report("Allow AXON in Privacy & Security → Microphone and Speech Recognition.")
        return
      }
      refresh()
    }
  }
  private func restartPhrase(failed:Bool) {
    cancel()
    if failed {
      failures = min(5, failures+1)
      retryAfter = Date().addingTimeInterval(Double(1 << failures))
      listeningState("retrying speech")
    }
  }
  private func listenForPhrase() {
    let locale = Locale(identifier:defaults.string(forKey:"voiceLocale") ?? "en-US")
    guard let r = SFSpeechRecognizer(locale:locale), r.supportsOnDeviceRecognition, r.isAvailable else {
      listeningState("local recognition unavailable")
      retryAfter = Date().addingTimeInterval(10)
      return
    }
    let audio = AVAudioEngine()
    let input = audio.inputNode
    let format = input.outputFormat(forBus:0)
    guard format.sampleRate > 0, format.channelCount > 0 else { restartPhrase(failed:true); return }
    let buffer = SFSpeechAudioBufferRecognitionRequest()
    buffer.requiresOnDeviceRecognition = true
    buffer.shouldReportPartialResults = true
    buffer.contextualStrings = ["Hey AXON","AXON"]
    let id = UUID()
    monitorID = id
    recognizer = r
    request = buffer
    monitoring = true
    recognition = r.recognitionTask(with:buffer) { [weak self] result,error in
      let raw = result?.bestTranscription.formattedString ?? ""
      let final = result?.isFinal == true
      let failed = error != nil
      Task { @MainActor in
        guard let self, self.monitorID == id, self.continuous else { return }
        self.receiveWake(raw,final:final,failed:failed)
      }
    }
    let signal = MicrophoneSignal()
    input.installTap(onBus:0,bufferSize:1024,format:format) { [weak self] pcm,_ in
      buffer.append(signal.prepare(pcm,amplify:true))
      guard signal.meterDue() else { return }
      let level = signal.level
      Task { @MainActor in
        guard let self, self.monitorID == id else { return }
        self.meter(level)
      }
    }
    engine = audio
    trackInput()
    do { try audio.start() } catch { restartPhrase(failed:true); return }
    indicator(true)
    listeningState("armed")
    renewal = Task { [weak self] in
      do { try await Task.sleep(for:.seconds(50)) } catch { return }
      guard let self, self.monitorID == id, self.monitoring else { return }
      self.restartPhrase(failed:false)
      self.refresh()
    }
  }
  private func receiveWake(_ raw:String,final:Bool,failed:Bool) {
    guard authorized, allowed(), availability.active, !muted, !speaker.isSpeaking else { cancel(); return }
    let command = WakeCall.command(raw)
    if monitoring {
      guard command != nil else {
        if failed || final { restartPhrase(failed:failed && Date().timeIntervalSince(inputStarted) < 2) }
        return
      }
      failures = 0
      monitoring = false
      wakeSession = true
      handsFree = true
      held = false
      followUp = false
      retried = false
      let id = gate.begin()
      guard gate.allow(id,microphone:true,speech:true,local:true) else { cancel(); return }
      status = "Listening…"
      listeningState("heard wake phrase")
      panel.orderFrontRegardless()
      deadline(18) { [weak self] in self?.report("I didn’t catch that. Please ask again.") }
    }
    guard wakeSession else { return }
    switch WakeUpdate.resolve(raw:raw,previous:transcript,final:final,failed:failed) {
    case .wait: return
    case .partial(let text):
      if transcript != text && gate.phase == .listening {
        transcript = text
        waitForPause(gate.id)
      }
    case .complete(let text):
      transcript = text
      commit(gate.id)
    case .recover(let text):
      recoverSpeech(gate.id,text)
    case .listenAgain:
      start(wake:true)
    }
  }

  private func recoverSpeech(_ id:UUID,_ text:String) {
    guard gate.id == id, authorized, allowed(), availability.active, !muted else { cancel(); return }
    if handsFree && directReplies && !isRoutine(text), let answer = QuickAnswer.answer(text) {
      cancel()
      let study = QuestionLanguage.studyAnswer(text) != nil
      if study { recordAnswer(text,answer,answerContext().0) }
      respond(answer,text:text,model:study)
    } else if handsFree && directReplies && !isRoutine(text) && defaults.bool(forKey:"localVoiceAnswers"),
              let q = HandsFree.question(text), q.split(separator:" ").count >= 4,
              q.lowercased().range(of:#"^(what|how|where|why|who|when|which|explain|describe|define|compare)\b"#,options:.regularExpression) != nil {
      cancel()
      askLocal(q,text:text,localOnly:true)
    } else if handsFree && !retried {
      start(wake:true,retry:true)
    } else {
      report("Speech interrupted. Please try again.")
    }
  }
  func testReply() {
    guard availability.active else { return }
    if monitoring { disableMonitor() }
    speaker.delegate = playbackCheck
    defaults.set("requested",forKey:"voicePlaybackCheck")
    say("Hi, I’m AXON. My spoken replies are on.")
  }
  private var engine: AVAudioEngine?
  private var health: InputHealth?
  private var retried = false
  private var inputStarted = Date.distantPast
  private var lastSpeech = Date.distantPast
  private func trackInput() {
    health = InputHealth(device:AVCaptureDevice.default(for:.audio)?.uniqueID,
                         now:ProcessInfo.processInfo.systemUptime)
    inputStarted = Date()
    lastSpeech = .distantPast
  }
  private func meter(_ level:Float) {
    health?.received(at:ProcessInfo.processInfo.systemUptime)
    if continuous && monitoring && lastSpeech == .distantPast && level > 0.006 { listeningState("input detected"); lastSpeech = Date() }
    if level > 0.018 { lastSpeech = Date() }
    if gate.phase == .listening && transcript.isEmpty && !held {
      if level > 0.006 {
        if status.hasPrefix("Very quiet") { status = "Listening…" }
      } else if Date().timeIntervalSince(inputStarted) > 3 && lastSpeech == .distantPast &&
                  !status.hasPrefix("Very quiet") {
        status = "Very quiet. Move closer or check Sound → Input."
      }
    }
    if training || gate.phase == .listening {
      levels = Array(levels.dropFirst()) + [min(1,CGFloat(level)*14)]
    }
  }
  private func waitForPause(_ token:UUID) {
    silence?.cancel()
    silence = Task { [weak self] in
      do { try await Task.sleep(for:.milliseconds(2100)) } catch { return }
      guard let self, self.gate.id == token, !self.held else { return }
      // Allow speech to continue while the recognizer catches up.
      for _ in 0..<10 {
        guard Date().timeIntervalSince(self.lastSpeech) < 0.55 else { break }
        do { try await Task.sleep(for:.milliseconds(150)) } catch { return }
      }
      if !Task.isCancelled && self.gate.id == token { self.finish() }
    }
  }
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var recognition: SFSpeechRecognitionTask?
  private var recognizer: SFSpeechRecognizer?
  private var pendingAnswer: Task<Void,Never>?
  private var timer: Task<Void,Never>?
  private var silence: Task<Void,Never>?
  private var held = false
  var allowed: () -> Bool = { false }
  var answerContext: () -> (UUID,String?) = { (UUID(),nil) }
  var recordAnswer: (String,String,UUID) -> Void = { _,_,_ in }
  var liveReply: (LiveResult) -> Void = { _ in }
  var isRoutine: (String) -> Bool = { _ in false }
  var route: (String) -> String = { _ in "Command unavailable." }
  let defaults = UserDefaults.standard
  lazy var panel: NSPanel = {
    let panel = NSPanel(contentRect:NSRect(x:0,y:0,width:410,height:188),
      styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    panel.level = .floating
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.isMovableByWindowBackground = true
    panel.hidesOnDeactivate = false
    panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
    panel.contentView = NSHostingView(rootView: VoiceOverlay(voice:self))
    panel.center()
    return panel
  }()
  func configure() {
    key.changed = { [weak self] down in
      guard let self else { return }
      if down { if !held { start(push:true) } }
      else if held { finish() }
    }
    if shortcut != 0 && !key.set(shortcut) {
      shortcut = 0
      report("Hold-to-talk shortcut unavailable. Choose another in Profile.")
    }
    for (name,reason,blocked) in [
      (NSWorkspace.willSleepNotification,"sleep",true),
      (NSWorkspace.didWakeNotification,"sleep",false),
      (NSWorkspace.sessionDidResignActiveNotification,"switch",true),
      (NSWorkspace.sessionDidBecomeActiveNotification,"switch",false)
    ] {
      NSWorkspace.shared.notificationCenter.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in
        Task { @MainActor in self?.suspend(reason,blocked:blocked) }
      }
    }
    for (name,blocked) in [("com.apple.screenIsLocked",true),("com.apple.screenIsUnlocked",false)] {
      DistributedNotificationCenter.default().addObserver(forName:.init(name),object:nil,queue:.main) { [weak self] _ in
        Task { @MainActor in self?.suspend("lock",blocked:blocked) }
      }
    }
    restoreEnrollment()
    if defaults.bool(forKey:"continuousHeyAxon") {
      continuous = true
      enabled = true
      directReplies = true
    }
  }
  func bind(_ n:Int) {
    if key.set(n) { shortcut = n; defaults.set(n,forKey:"talkKey") }
    else { report("Shortcut unavailable. Choose another combination.") }
  }
  func deadline(_ seconds:Int,_ action:@escaping @MainActor () -> Void) {
    timer?.cancel()
    timer = Task {
      do { try await Task.sleep(for:.seconds(seconds)); action() } catch {}
    }
  }
  func stopInput() {
    if let engine { engine.stop(); engine.inputNode.removeTap(onBus:0) }
    engine = nil
    health = nil
    silence?.cancel()
  }
  func cancel(keepingThread:Bool = false) {
    nextTurn?.cancel()
    nextTurn = nil
    if !keepingThread { thread = VoiceConversation(); followUp = false }
    renewal?.cancel()
    wakeSession = false
    if continuous { listeningState(muted ? "off" : "paused") }
    pendingAnswer?.cancel()
    pendingAnswer = nil
    setupVisible = false
    setupBusy = false
    guided = false
    if training { disableWake() }
    monitorID = UUID()
    monitoring = false
    indicator(false)
    timer?.cancel()
    awaitingFollow = false
    held = false
    gate.cancel()
    stopInput()
    recognition?.cancel()
    recognition = nil
    recognizer = nil
    request = nil
    speaker.stopSpeaking(at:.immediate)
    panel.orderOut(nil)
    levels = Array(repeating:0,count:32)
    transcript = ""
    status = "Ready"
  }
  func report(_ message:String) {
    cancel()
    status = message
    if handsFree && !muted && !monitoring && availability.active { say(message) }
    panel.orderFrontRegardless()
    deadline(7) { [weak self] in self?.cancel() }
  }
  var authorized:Bool {
    AVCaptureDevice.authorizationStatus(for:.audio) == .authorized && SFSpeechRecognizer.authorizationStatus() == .authorized
  }
  func start(push:Bool = false, wake:Bool = false, follow:Bool = false, retry:Bool = false) {
    retried = retry
    handsFree = wake
    cancel(keepingThread:follow)
    followUp = follow
    guard availability.active else { return }
    guard !muted else { return }
    guard allowed() else { report("Finish editing or close the open sheet first."); return }
    held = push
    let token = gate.begin()
    status = "Checking permissions…"
    panel.orderFrontRegardless()
    deadline(30) { [weak self] in self?.cancel() }
    Task {
      let mic = await AVCaptureDevice.requestAccess(for:.audio)
      guard token == gate.id else { return }
      guard mic else { report("Allow Microphone in System Settings → Privacy & Security."); return }
      let speech = await withCheckedContinuation { continuation in
        SFSpeechRecognizer.requestAuthorization { continuation.resume(returning:$0 == .authorized) }
      }
      guard token == gate.id else { return }
      guard speech else { report("Allow Speech Recognition in Privacy & Security."); return }
      let locale = Locale(identifier:defaults.string(forKey:"voiceLocale") ?? "en-US")
      guard let r = SFSpeechRecognizer(locale:locale), r.isAvailable, r.supportsOnDeviceRecognition else {
        report("On-device speech unavailable for this language. Use the keyboard."); return
      }
      if follow && (!conversationOn || !allowed() || muted || !availability.active) { cancel(); return }
      guard gate.allow(token,microphone:mic,speech:speech,local:r.supportsOnDeviceRecognition) else { return }
      listen(r,token)
    }
  }
  func listen(_ r:SFSpeechRecognizer,_ token:UUID) {
    let audio = AVAudioEngine()
    guard AVCaptureDevice.default(for:.audio) != nil else { report("No microphone found."); return }
    let input = audio.inputNode
    let format = input.outputFormat(forBus:0)
    guard format.sampleRate > 0, format.channelCount > 0 else { report("Microphone unavailable."); return }
    let buffer = SFSpeechAudioBufferRecognitionRequest()
    buffer.requiresOnDeviceRecognition = true
    buffer.shouldReportPartialResults = true
    buffer.contextualStrings = ["AXON","Codex","refocus","incubate"]
    recognizer = r
    request = buffer
    recognition = r.recognitionTask(with:buffer) { [weak self] result,error in
      let text = result?.bestTranscription.formattedString
      let final = result?.isFinal == true
      Task { @MainActor in
        guard let self, self.gate.id == token else { return }
        if let text, !text.trim.isEmpty { self.transcript = text }
        if self.followUp && (error != nil || final) && self.transcript.trim.isEmpty {
          self.cancel()
          return
        }
        if error != nil {
          if self.followUp { self.finishFollowUp(token); return }
          if self.handsFree && !self.transcript.trim.isEmpty {
            self.recoverSpeech(token,self.transcript)
            return
          }
          if self.gate.phase == .listening && !self.retried && self.transcript.trim.isEmpty &&
             !self.held && self.authorized && self.allowed() && !self.muted && self.availability.active {
            self.start(wake:self.handsFree,follow:self.followUp,retry:true)
          } else { self.report("Speech interrupted. Please try again.") }
          return
        }
        if final { self.commit(token); return }
        if !self.held && self.gate.phase == .listening {
          if !self.transcript.trim.isEmpty { self.waitForPause(token) }
        }
      }
    }
    let signal = MicrophoneSignal()
    input.installTap(onBus:0,bufferSize:1024,format:format) { [weak self] pcm,_ in
      buffer.append(signal.prepare(pcm,amplify:true))
      guard signal.meterDue() else { return }
      let level = signal.level
      Task { @MainActor in
        guard let self, self.gate.id == token, self.gate.phase == .listening else { return }
        guard self.authorized else { self.report("Microphone or speech access revoked."); return }
        self.meter(level)
      }
    }
    engine = audio
    trackInput()
    do { try audio.start() } catch { report("Couldn’t start microphone. Check input settings."); return }
    if followUp {
      indicator(true)
      listeningState("follow-up")
      status = "Listening for a follow-up… Say “That’s all” to finish."
      deadline(VoiceConversation.window) { [weak self] in
        guard let self, self.gate.id == token else { return }
        if self.transcript.trim.isEmpty { self.cancel() }
        else { self.finish() }
      }
      return
    }
    status = held ? "Listening · release to send" : (handsFree && retried ? "Listening again · repeat just the question" : "Listening…")
    deadline(22) { [weak self] in
      guard let self, self.gate.id == token else { return }
      self.report("Listening timed out. Nothing sent. Check Sound → Input.")
    }
  }
  func finish() {
    held = false
    if gate.phase == .asking { cancel(); return }
    guard gate.phase == .listening else { return }
    gate.finish()
    stopInput()
    request?.endAudio()
    status = "Finishing…"
    let token = gate.id
    deadline(4) { [weak self] in
      guard let self, self.gate.id == token else { return }
      if self.followUp { self.finishFollowUp(token) }
      else if self.handsFree { self.recoverSpeech(token,self.transcript) }
      else { self.report("No final transcript. Try again.") }
    }
  }
  private func finishFollowUp(_ token:UUID) {
    // A partial turn can only answer locally. It cannot execute a command.
    guard !transcript.trim.isEmpty, HandsFree.question(transcript) != nil || QuickAnswer.answer(transcript) != nil else { cancel(); return }
    commit(token,partial:true)
  }
  func commit(_ token:UUID,partial:Bool = false) {
    guard gate.accept(token,authorized:authorized), allowed() else { cancel(); return }
    var text = transcript.trim
    if followUp && !partial && continuous && directReplies, let command = WakeCall.command(text) {
      if command.isEmpty { start(wake:true); return }
      followUp = false
      handsFree = true
      text = command
    }
    cancel(keepingThread:followUp)
    answerTranscript(text)
  }
  #if DESKTOP_SMOKE
  private(set) var simulatedReply = ""
  var simulatedContext:String? { thread.context }
  func simulateTurn(_ text:String,follow:Bool) async {
    cancel(keepingThread:follow)
    simulatedReply = ""
    followUp = follow
    handsFree = true
    directReplies = true
    answerTranscript(text)
    await pendingAnswer?.value
  }
  func simulateQuestion(_ text:String) async {
    handsFree = true
    directReplies = true
    answerTranscript(text)
    await pendingAnswer?.value
    cancel()
    directReplies = false
    handsFree = false
  }
  #endif
  private func answerTranscript(_ raw:String) {
    let text = followUp ? (WakeCall.command(raw) ?? raw) : raw
    if followUp && (!conversationOn || text.isEmpty || VoiceConversation.ends(text)) { cancel(); return }
    guard !text.isEmpty else { report("I didn’t hear a question."); return }
    guard !["cancel","never mind","nevermind"].contains(text.lowercased()) else { return }
    if (!handsFree || directReplies) && !isRoutine(text), let answer = QuickAnswer.answer(text) {
      if !followUp && QuestionLanguage.studyAnswer(text) != nil { recordAnswer(text,answer,answerContext().0) }
      respond(answer,text:text,model:QuestionLanguage.studyAnswer(text) != nil)
      return
    }
    if (!handsFree || directReplies) && !isRoutine(text),
       let question = HandsFree.question(text) {
      // A passively captured follow-up is local only. Actions still require review.
      if followUp {
        askLocal(question,text:text,localOnly:true)
        return
      }
      if let request = LiveRequest.parse(question) {
        askOnline(request,text:text)
        return
      }
      if defaults.bool(forKey:"localVoiceAnswers") || (WebFallback.enabled && WebFallback.eligible(question)) {
        askLocal(question,text:text)
        return
      }
      respond("I don’t have an answer for that yet. Try asking about the time, your day, or your current task.", text:text)
      return
    }
    if followUp {
      // Never treat background conversation as permission to run an action.
      cancel()
      respond("For a command, say Hey AXON first.",text:text,continueChat:false)
      return
    }
    if handsFree && !(directReplies && HandsFree.automatic(text)) {
      if handsFree { say("Please review this command in AXON.") }
      let alert = NSAlert()
      alert.messageText = "Run this voice command?"
      alert.informativeText = text
      alert.addButton(withTitle:"Cancel")
      alert.addButton(withTitle:"Run")
      NSApp.activate()
      let pending = gate.id
      guard alert.runModal() == .alertSecondButtonReturn, allowed(), !muted, pending == gate.id, authorized else { return }
    }
    let full = route(text)
    if NSApp.windows.contains(where: { $0 is NotebookWindow && $0.isVisible }) { return }
    respond(full,text:text,continueChat:false)
  }
  func askOnline(_ request: LiveRequest,text:String) {
    let id = gate.id
    status = "Checking live sources…"
    if defaults.bool(forKey:"keepTranscript") { transcript = text }
    panel.orderFrontRegardless()
    pendingAnswer = Task { [weak self] in
      let result = await LiveAnswers.resolve(request,spoken:true)
      guard let self, !Task.isCancelled, self.gate.id == id else { return }
      guard self.availability.active, !self.muted, self.allowed() else { self.cancel(); return }
      self.pendingAnswer = nil
      self.liveReply(result)
      self.respond(result.spoken,text:text,online:true)
    }
  }
  func askLocal(_ question:String,text:String,localOnly:Bool = false) {
    let id = gate.id
    status = "Thinking on this Mac…"
    if defaults.bool(forKey:"keepTranscript") { transcript = text }
    panel.orderFrontRegardless()
    pendingAnswer = Task { [weak self] in
      let (epoch,prior) = self?.answerContext() ?? (UUID(),nil)
      let spokenContext = self?.followUp == true ? self?.thread.context : nil
      let (answer,live) = await WebFallback.answer(question,spoken:true,prior:prior,localOnly:localOnly,spokenContext:spokenContext) {
        self?.status = "Checking live sources…"
      }
      guard let self, !Task.isCancelled, self.gate.id == id else { return }
      guard self.availability.active, !self.muted, self.allowed() else { self.cancel(); return }
      self.pendingAnswer = nil
      if let live { self.liveReply(live) } else if !self.followUp { self.recordAnswer(question,answer,epoch) }
      self.respond(answer,text:text,model:live == nil,online:live != nil)
    }
  }
  func respond(_ full:String,text:String,model:Bool = false,online:Bool = false,continueChat:Bool = true) {
    let full = full.trim.nonEmpty ?? "Please ask me again."
    let length = [110,220,350][min(2,max(0,defaults.integer(forKey:"voiceStyle")))]
    let answer = !online && !model && full.count > length ? String(full.prefix(length)) + "…" : full
    let continueListening = continueChat && conversationOn && allowed() && !muted && availability.active
    if continueListening { thread.append(text,answer) } else { thread = VoiceConversation() }
    if defaults.bool(forKey:"keepTranscript") { transcript = text }
    status = model ? "Local AI · " + answer : answer
    panel.orderFrontRegardless()
    #if DESKTOP_SMOKE
    simulatedReply = answer
    #else
    say(answer)
    if continueListening { scheduleTurn(); return }
    #endif
    if handsFree || !defaults.bool(forKey:"voicePin") {
      deadline(handsFree ? 1 : 6) { [weak self] in
        self?.panel.orderOut(nil)
        self?.transcript = ""
        self?.status = "Ready"
      }
    }
  }
}

// AVAudioEngine serializes callbacks for a given tap. Keep mutable DSP state there.
private final class AcousticInput: @unchecked Sendable {
  var detector: WakeWordDetector
  init(_ detector:WakeWordDetector) { self.detector = detector }
  func read(_ pcm:AVAudioPCMBuffer) -> WakeWordDetector.Phrase? {
    guard let samples = pcm.floatChannelData?[0] else { return nil }
    return detector.consume(Array(UnsafeBufferPointer(start:samples,count:Int(pcm.frameLength))),
                            rate:Int(pcm.format.sampleRate))
  }
}
extension Voice {
  func setupWake(_ message: String = "Save 3 “Hey AXON” sound patterns on this Mac and listen at login. No raw audio saved. Plans may be spoken aloud. Timers can start without a click.") {
    guard !muted else { return }
    cancel()
    disableWake()
    status = message
    setupVisible = true
    panel.orderFrontRegardless()
  }

  func beginSetup() {
    guard setupVisible, !setupBusy, !muted else { return }
    guard allowed() else { setupWake("Finish editing or close the open sheet first."); return }
    setupBusy = true
    status = "Allow Microphone and Speech Recognition when macOS asks."
    let token = gate.id
    Task {
      let mic = await AVCaptureDevice.requestAccess(for:.audio)
      guard token == gate.id else { return }
      guard mic else { setupWake("Allow AXON in System Settings → Privacy & Security → Microphone, then retry."); return }
      let speech = await withCheckedContinuation { continuation in
        SFSpeechRecognizer.requestAuthorization { continuation.resume(returning:$0 == .authorized) }
      }
      guard token == gate.id else { return }
      guard speech else { setupWake("Allow AXON in Privacy & Security → Speech Recognition, then retry."); return }
      let locale = Locale(identifier:defaults.string(forKey:"voiceLocale") ?? "en-US")
      guard let r = SFSpeechRecognizer(locale:locale), r.supportsOnDeviceRecognition, r.isAvailable else {
        setupWake("On-device speech unavailable. Check your language and Dictation settings."); return
      }
      guard allowed(), !muted else { setupWake("Close any open sheet and retry."); return }
      guided = true
      speaker.stopSpeaking(at:.immediate)
      detector.templates = []
      nextSample()
    }
  }

  private func nextSample() {
    guard guided, authorized, !muted, allowed() else { cancel(); return }
    training = true
    monitor()
  }

  private func trainingIssue(_ message:String) {
    if guided { setupWake(message) } else { report(message) }
  }

  private func disableMonitor() {
    if continuous { cancel(); return }
    monitorID = UUID()
    stopInput()
    monitoring = false
    indicator(false)
  }
  func disableWake() {
    continuous = false
    defaults.set(false,forKey:"continuousHeyAxon")
    directReplies = false
    enabled = false
    training = false
    monitorID = UUID()
    if monitoring { stopInput() }
    monitoring = false
    indicator(false)
  }
  func enroll() {
    guard !muted else { return }
    disableWake()
    cancel()
    training = true
    let token = monitorID
    Task {
      let ok = await AVCaptureDevice.requestAccess(for:.audio)
      guard token == monitorID, training, !muted else { return }
      guard ok else { disableWake(); report("Microphone permission required."); return }
      monitor()
    }
  }
  func refresh() {
    guard !muted, availability.active else { return }
    if (awaitingFollow || followUp) && (!allowed() || !conversationOn || !authorized) {
      cancel()
      return
    }
    if awaitingFollow { return }
    if let health, monitoring || gate.phase == .listening {
      guard AVCaptureDevice.authorizationStatus(for:.audio) == .authorized,
            (training || authorized) else { report("Check microphone and speech permissions."); return }
      if health.interrupted(running:engine?.isRunning == true,
                            device:AVCaptureDevice.default(for:.audio)?.uniqueID,
                            now:ProcessInfo.processInfo.systemUptime) {
        if followUp { cancel(); return }
        if training { disableWake(); trainingIssue("Input changed. Try setup again.") }
        else if monitoring {
          disableMonitor()
          retryAfter = Date().addingTimeInterval(1)
        } else if !retried && transcript.trim.isEmpty && !held && allowed() && !muted {
          start(wake:handsFree, follow:followUp, retry:true)
        } else { report("Microphone interrupted. Please repeat your command.") }
        return
      }
    }
    guard enabled, !training else { return }
    guard authorized, !muted else {
      if continuous {
        let missingMic = AVCaptureDevice.authorizationStatus(for:.audio) != .authorized
        listeningState(missingMic ? "microphone permission required" : "speech permission required")
      }
      if monitoring { cancel(); report("Voice access revoked. Check Privacy & Security.") }
      return
    }
    guard Date() >= retryAfter else { return }
    guard allowed(), !speaker.isSpeaking, !panel.isVisible, gate.phase == .idle, pendingAnswer == nil else {
      if monitoring { disableMonitor() }
      return
    }
    if !monitoring {
      guard AVCaptureDevice.default(for:.audio) != nil else { listeningState("no input device"); return }
      if continuous { listenForPhrase() } else { monitor() }
    }
  }
  func monitor() {
    guard availability.active, !muted, !monitoring, engine == nil, training || (enabled && authorized && allowed()),
      AVCaptureDevice.default(for:.audio) != nil else {
      if training { disableWake(); trainingIssue("Microphone unavailable. Check your input and try again.") }
      else { retryAfter = Date().addingTimeInterval(2) }
      return
    }
    let audio = AVAudioEngine()
    let input = audio.inputNode
    let format = input.outputFormat(forBus:0)
    guard format.sampleRate > 0, format.channelCount > 0 else { retryAfter = Date().addingTimeInterval(15); report("No audio input."); return }
    monitorID = UUID()
    let token = monitorID
    let analyzer = AcousticInput(detector)
    let signal = MicrophoneSignal()
    input.installTap(onBus:0,bufferSize:1024,format:format) { [weak self] pcm,_ in
      if signal.meterDue() {
        _ = signal.prepare(pcm,amplify:false)
        let level = signal.level
        Task { @MainActor in
          guard let self, self.monitorID == token, self.monitoring else { return }
          self.meter(level)
        }
      }
      guard let phrase = analyzer.read(pcm) else { return }
      Task { @MainActor in
        guard let self, self.monitorID == token, self.monitoring else { return }
        if self.training {
          self.disableWake()
          if let first = self.detector.templates.first, WakeWordDetector.distance(first,phrase) > 0.26 {
            self.trainingIssue("Sample differed. Try again in a quiet room."); return
          }
          self.detector.templates.append(phrase)
          if self.detector.templates.count == 3 {
            let enrolled = self.detector
            if !enrolled.templates.allSatisfy({ enrolled.matches($0) }) {
              var tuned = enrolled
              while tuned.sensitivity < 1 && !tuned.templates.allSatisfy({ tuned.matches($0) }) {
                tuned.sensitivity = min(1,tuned.sensitivity + 0.05)
              }
              guard tuned.templates.allSatisfy({ tuned.matches($0) }) else {
                self.detector.templates = []
                self.trainingIssue("Samples varied too much. Try again at a steady pace in a quiet room.")
                return
              }
              self.detector = tuned
            }
          }
          if self.guided {
            if self.detector.templates.count < 3 {
              self.status = "Got it. Wait for the next prompt…"
              self.deadline(1) { [weak self] in self?.nextSample() }
            } else {
              self.cancel()
              self.defaults.set(true,forKey:"voiceSpeak")
              self.directReplies = true
              self.enabled = true
              self.saveEnrollment(guided:true)
              guard self.saved else { return }
              self.say("Your wake phrase is saved. I’m ready.")
              self.status = "Ready. When MIC appears, say “Hey AXON”, pause for Listening, then ask “What time is it?”"
              self.panel.orderFrontRegardless()
              self.deadline(4) { [weak self] in self?.panel.orderOut(nil); self?.refresh() }
            }
            return
          }
          self.report("Learned sample \(self.detector.templates.count) of 3.")
        } else if self.enabled && self.allowed() && !self.speaker.isSpeaking && self.detector.matches(phrase) {
          self.start(wake:true)
        }
      }
    }
    engine = audio
    trackInput()
    monitoring = true
    do { try audio.start() } catch { retryAfter = Date().addingTimeInterval(15); report("Input could not start."); return }
    indicator(true)
    if training {
      status = guided ? "Sample \(detector.templates.count + 1) of 3 · Say “Hey AXON” once, then pause." : "Say Hey AXON or your custom phrase once."
      panel.orderFrontRegardless()
      deadline(8) { [weak self] in self?.disableWake(); self?.trainingIssue("No clear phrase. Try again.") }
    }
  }
}

extension Voice {
  func restoreEnrollment() {
    do {
      guard let profile = try wakeStore.load() else { return }
      detector = try profile.restore()
      saved = true
      directReplies = profile.guided
      enabled = defaults.bool(forKey:"wakeAutomatic")
      if enabled && !muted && !authorized {
        report("Wake phrase saved. Allow Microphone and Speech Recognition using the mic button.")
      }
    } catch { report("Couldn't read saved wake samples. Choose Set up Hey AXON to retrain.") }
  }

  func saveEnrollment(guided:Bool) {
    do {
      try wakeStore.save(WakeProfile(detector,guided:guided))
      saved = true
      directReplies = guided
      defaults.set(enabled,forKey:"wakeAutomatic")
    } catch {
      saved = false
      defaults.set(false,forKey:"wakeAutomatic")
      report("Couldn’t save your wake samples. Check storage and try again.")
    }
  }

  func setAutomatic(_ value:Bool) {
    if !value {
      defaults.set(false,forKey:"wakeAutomatic")
      let wasGuided = directReplies
      disableWake()
      cancel()
      directReplies = saved && wasGuided
      return
    }
    guard !continuous, !muted, detector.templates.count == 3 else { return }
    enabled = true
    saveEnrollment(guided:directReplies)
    if !authorized { report("Use the mic button to allow speech and microphone access.") }
  }

  func forgetWake() {
    setAutomatic(false)
    detector = WakeWordDetector()
    saved = false
    do { try wakeStore.forget() }
    catch { report("Unable to remove the saved wake file. Listening is off.") }
  }

  func suspend(_ reason:String, blocked:Bool) {
    availability.update(reason,blocked:blocked)
    if blocked { cancel() }
  }

  func enableLogin() {
    do {
      if SMAppService.mainApp.status == .notRegistered { try SMAppService.mainApp.register() }
      let state = SMAppService.mainApp.status
      defaults.set(state == .enabled ? "enabled" : (state == .requiresApproval ? "approval" : "unavailable"), forKey:"wakeLoginResult")
    } catch { defaults.set(error.localizedDescription,forKey:"wakeLoginResult") }
  }

  func say(_ answer:String) {
    guard availability.active, defaults.bool(forKey:"voiceSpeak") else { return }
    speaker.stopSpeaking(at:.immediate)
    let utterance = AVSpeechUtterance(string:String(answer.prefix(350)))
    utterance.voice = defaults.string(forKey:"voiceID").flatMap { AVSpeechSynthesisVoice(identifier:$0) }
      ?? AVSpeechSynthesisVoice(language:defaults.string(forKey:"voiceLocale") ?? "en-US")
    utterance.rate = defaults.object(forKey:"voiceRate") as? Float ?? 0.5
    utterance.volume = defaults.object(forKey:"voiceVolume") as? Float ?? 0.8
    speaker.speak(utterance)
  }
}

// Record only whether the explicit test utterance completed, never its content.
private final class PlaybackCheck: NSObject, AVSpeechSynthesizerDelegate {
  func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer,didFinish utterance:AVSpeechUtterance) {
    if UserDefaults.standard.string(forKey:"voicePlaybackCheck") == "requested" {
      UserDefaults.standard.set("finished",forKey:"voicePlaybackCheck")
      synthesizer.delegate = nil
    }
  }
  func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer,didCancel utterance:AVSpeechUtterance) {
    UserDefaults.standard.set("cancelled",forKey:"voicePlaybackCheck")
    synthesizer.delegate = nil
  }
}
