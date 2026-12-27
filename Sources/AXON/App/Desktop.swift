import Carbon
import SwiftUI

final class Shortcut {
  static let names = ["⌥ Space", "⌃ ⌥ Space", "⌘ ⇧ Space", "⌃ ⌥ A", "Off"]
  var key: EventHotKeyRef?
  var fire: () -> Void = {}
  init() {
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { next, event, p in
        var id = EventHotKeyID()
        guard let event, GetEventParameter(event,EventParamName(kEventParamDirectObject),
          EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr,
          id.signature == 0x41584F4E else { return CallNextEventHandler(next,event) }
        if let p { Unmanaged<Shortcut>.fromOpaque(p).takeUnretainedValue().fire() }
        return noErr
      }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
  }
  func set(_ index: Int) -> Bool {
    if index == 4 {
      if let key { UnregisterEventHotKey(key) }
      key = nil
      return true
    }
    var replacement: EventHotKeyRef?
    let mods = [optionKey, controlKey | optionKey, cmdKey | shiftKey, controlKey | optionKey]
    guard mods.indices.contains(index),
      RegisterEventHotKey(
        UInt32(index == 3 ? kVK_ANSI_A : kVK_Space), UInt32(mods[index]),
        EventHotKeyID(signature: 0x4158_4F4E, id: UInt32(index)), GetApplicationEventTarget(), 0,
        &replacement) == noErr
    else { return false }
    if let key { UnregisterEventHotKey(key) }
    key = replacement
    return true
  }
}
#if !DESKTOP_SMOKE
  @main
#endif
@MainActor final class Desktop: NSObject, NSApplicationDelegate, NSWindowDelegate {
  static func main() {
    let app = NSApplication.shared
    let delegate = Desktop()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
  }
  let model: Companion, hotkey = Shortcut()
  init(store: LocalStore = LocalStore()) {
    model = Companion(store: store)
    super.init()
  }
  lazy var journal = JournalWindowController(
    directory: model.store.url.deletingLastPathComponent().appending(path: "Journal"))
  @objc func showJournal() {
    model.voice.cancel(); model.conversation = Conversation()
    let visible = window.isVisible
    if window.attachedSheet == nil { window.orderOut(nil) }
    model.notebook=journal.session
    journal.window.openLibrary={ [weak self] in
      guard let self,self.journal.session.unlocked,self.model.panel==nil else{return}
      self.present(false)
      self.model.openMap("library")
    }
    journal.session.offerAction = { [weak self] action, text in
      guard let self, self.journal.session.unlocked, self.model.panel == nil else { return }
      self.journal.window.performClose(nil)
      self.present(false)
      switch action {
      case .task: self.model.edit(WorkTask(title:text))
      case .reminder:
        self.model.reminder = Reminder(title:text,due:Date().addingTimeInterval(3600))
        self.model.panel = .reminder
      case .goal:
        self.model.pendingFact = PersonalFact(text:text,kind:.goal,source:"Approved suggestion")
        self.model.panel = .memoryCenter
      case .plan: self.model.handleAgent("plan today")
      }
    }
    journal.window.makeTask = { [weak self] text in
      guard let self, self.journal.session.unlocked, self.model.panel == nil,
            !text.isEmpty else { return }
      self.journal.window.performClose(nil)
      self.present(false)
      self.model.edit(WorkTask(title:text))
    }
    journal.present { [weak self] in
      guard let self else { return }
      if visible {
        self.window.makeKeyAndOrderFront(nil)
        self.model.requestFocus.send()
      }
    }
  }
  var status: NSStatusItem!, window: NSWindow!, previous: NSRunningApplication?
  var timer: Timer?
  func applicationDidFinishLaunching(_ notification: Notification) {
    let m = model
    m.checkSources()
    NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { _ in Task { @MainActor in m.checkSources() } }
    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 766, height: 683),
      styleMask: [.titled, .closable, .fullSizeContentView, .resizable], backing: .buffered,
      defer: false)
    window.title = "AXON"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isMovableByWindowBackground = true
    window.isReleasedWhenClosed = false
    window.delegate = self
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    window.standardWindowButton(.zoomButton)?.isHidden = true
    window.standardWindowButton(.miniaturizeButton)?.isHidden = true
    let host = NSHostingView(rootView: Home(m: m))
    host.sizingOptions = []
    window.contentView = host
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let icon = ImageRenderer(
      content: Mark().fill(.black, style: .init(eoFill: true)).frame(width: 19, height: 19))
    icon.scale = 2
    status.button?.image = icon.nsImage
    status.button?.image?.isTemplate = true
    status.button?.setAccessibilityLabel("AXON")
    let menu = NSMenu()
    menu.addItem(withTitle:"Turn Microphone Off",action:#selector(toggleMicrophone),keyEquivalent:"").target = self
    menu.addItem(.separator())
    menu.addItem(withTitle: "Show AXON", action: #selector(expand), keyEquivalent: "")
    menu.addItem(withTitle: "AXON Journal", action: #selector(showJournal), keyEquivalent: "j")
    menu.addItem(withTitle: "Compact assistant", action: #selector(toggle), keyEquivalent: "")
    menu.addItem(withTitle: "Hide", action: #selector(hideWindow), keyEquivalent: "w")
    menu.addItem(withTitle:"Set up Hey AXON…",action:#selector(setupVoice),keyEquivalent:"")
    menu.addItem(withTitle:"Speak to AXON",action:#selector(speak),keyEquivalent:"")
    menu.addItem(.separator())
    menu.addItem(
      withTitle: "Quit AXON", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    status.menu = menu
    let main = NSMenu()
    let item = main.addItem(withTitle: "AXON", action: nil, keyEquivalent: "")
    item.submenu = menu.copy() as? NSMenu
    let edit = main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "")
    edit.submenu = NSMenu(title: "Edit")
    for (name, k) in [
      ("Undo", "z"), ("Cut", "x"), ("Copy", "c"), ("Paste", "v"), ("Select All", "a"),
    ] {
      edit.submenu?.addItem(
        withTitle: name,
        action: NSSelectorFromString(
          name.prefix(1).lowercased() + name.dropFirst().replacingOccurrences(of: " ", with: "")
            + ":"), keyEquivalent: k)
    }
    edit.submenu?.insertItem(
      withTitle: "Redo", action: NSSelectorFromString("redo:"), keyEquivalent: "Z", at: 1)
    NSApp.mainMenu = main
    m.voice.allowed = { [weak self] in
      guard let self else { return false }
      if UserDefaults.standard.bool(forKey:"micOnlyInAXON") && !(NSApp.isActive && window.isVisible && !window.isMiniaturized) { return false }
      return NSApp.modalWindow == nil && !model.running && model.panel == nil && model.input.isEmpty && !model.noteMode
        && window.attachedSheet == nil && !NSApp.windows.contains { $0 is NotebookWindow && $0.isVisible }
    }
    m.voice.isRoutine = { [weak m] text in
      let name = text.trim.trimmingCharacters(in:CharacterSet(charactersIn:".?!"))
      return m?.data.routines.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame } ?? false
    }
    m.voice.allowConversation = { [weak m] in m?.temporary == false }
    m.voice.answerContext = { [weak m] in (m?.exchangeID ?? UUID(),m?.contextForAnswer()) }
    m.voice.recordAnswer = { [weak m] in m?.recordAnswer($0,$1,$2) }
    m.voice.liveReply = { [weak m] result in
      m?.modelAnswer?.cancel()
      m?.presentLive(result)
    }
    m.voice.route = { [weak m] in m?.spoken($0) ?? "AXON closed." }
    m.voice.indicator = { [weak self] active in self?.updateMicrophone(active) }
    updateMicrophone(false)
    #if !DESKTOP_SMOKE
    m.voice.configure()
    #endif
    m.openJournal = { [weak self] in self?.showJournal() }
    hotkey.fire = { [weak self] in self?.toggle() }
    m.shortcut = hotkey.set
    m.configure = { [weak self] in
      self?.window.level = self?.model.data.preferences.floating == true ? .floating : .normal
    }
    m.show = { [weak self] compact in self?.present(compact) }
    m.dismiss = { [weak self] in self?.hideWindow() }
    #if !DESKTOP_SMOKE
      if !hotkey.set(m.data.preferences.shortcut) {
        m.feedback = "Shortcut unavailable. Choose another in Profile."
        m.data.preferences.shortcut = 4
      }
    #endif
    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
      Task { @MainActor in m.tick(Date()); m.voice.refresh() }
    }
    expand()
    if CommandLine.arguments.contains("--enable-hands-free") {
      UserDefaults.standard.set(true,forKey:"voiceSpeak")
      if FileManager.default.isExecutableFile(atPath:LocalAnswers.binary.path) {
        UserDefaults.standard.set(true,forKey:"localVoiceAnswers")
      }
      m.voice.enableLogin()
      UserDefaults.standard.set(m.voice.authorized,forKey:"wakeAccessReady")
      if m.voice.saved { m.voice.setAutomatic(true) } else { setupVoice() }
      m.voice.testReply()
    }
    if CommandLine.arguments.contains("--enable-conversation") {
      UserDefaults.standard.set(true,forKey:"voiceConversation")
    }
    if CommandLine.arguments.contains("--enable-phrase") {
      m.voice.enablePhrase()
    }
    if CommandLine.arguments.contains("--setup-voice") { setupVoice() }
  }
  @objc func setupVoice() { model.voice.setupWake() }
  @objc func speak() { model.voice.start() }
  @objc func toggleMicrophone() { model.voice.muted.toggle() }
  func updateMicrophone(_ active:Bool) {
    let off = model.voice.muted
    let label = off ? "Turn Microphone On" : "Turn Microphone Off"
    for menu in [status.menu,NSApp.mainMenu?.items.first?.submenu] {
      for item in menu?.items ?? [] {
        if item.action == #selector(toggleMicrophone) {
          item.title = label
          item.image = NSImage(systemSymbolName:off ? "mic" : "mic.slash",accessibilityDescription:nil)
        } else if item.action == #selector(speak) || item.action == #selector(setupVoice) {
          item.isHidden = off
        }
      }
    }
    let state = off ? "off" : (active ? "listening" : "idle")
    status.length = off || active ? NSStatusItem.variableLength : NSStatusItem.squareLength
    status.button?.title = off ? " OFF" : (active ? " MIC" : "")
    status.button?.toolTip = "AXON microphone " + state
    status.button?.setAccessibilityLabel("AXON microphone " + state)
  }
  @objc func expand() { present(false) }
  @objc func toggle() {
    if window.attachedSheet != nil {
      NSApp.activate()
      window.makeKeyAndOrderFront(nil)
      return
    }
    if window.isVisible && model.compact && NSApp.isActive { hideWindow() } else { present(true) }
  }
  func present(_ compact: Bool) {
    if !NSApp.isActive { previous = NSWorkspace.shared.frontmostApplication }
    let change = window.isVisible && model.compact != compact
    if change { remember() }
    model.compact = compact
    window.standardWindowButton(.closeButton)?.isHidden = compact
    model.configure()
    let screen = window.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
    let size = NSSize(
      width: min(screen.width, compact ? 610 : 766), height: min(screen.height, compact ? 170 : 685)
    )
    window.minSize = NSSize(
      width: min(screen.width, 460), height: min(screen.height, compact ? 135 : 460))
    if !window.isVisible || change {
      var frame = NSRect(
        x: screen.midX - size.width / 2, y: screen.midY - size.height / 2, width: size.width,
        height: size.height)
      if let str = UserDefaults.standard.string(forKey: positionKey) {
        let saved = NSRectFromString(str)
        if NSScreen.screens.contains(where: { $0.visibleFrame.contains(saved) }) { frame = saved }
      }
      window.setFrame(
        frame, display: true,
        animate: change && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    model.requestFocus.send()
  }
  var positionKey: String { model.compact ? "CompactFrame" : "ExpandedFrame" }
  func remember() { UserDefaults.standard.set(NSStringFromRect(window.frame), forKey: positionKey) }
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    hideWindow()
    return false
  }
  @objc func hideWindow() {
    if NSApp.keyWindow is NotebookWindow {
      journal.session.close()
      return
    }
    guard window.attachedSheet == nil else { return }
    if UserDefaults.standard.bool(forKey:"micOnlyInAXON") { model.voice.cancel() }
    remember()
    window.orderOut(nil)
    if NSApp.isActive { previous?.activate() }
    previous = nil
  }
  func applicationDidResignActive(_ notification:Notification) {
    if UserDefaults.standard.bool(forKey:"micOnlyInAXON") { model.voice.cancel() }
  }
  func applicationWillTerminate(_ notification: Notification) { LocalAnswers.shared.stop(); if window.isVisible { remember() } }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    expand()
    return true
  }
}
