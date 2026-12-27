import AppKit
import SwiftUI

final class NotebookWindow: NSWindow {
  weak var journal: JournalSession?
  var openLibrary:(()->Void)?
  var makeTask: ((String)->Void)?
  override func sendEvent(_ event: NSEvent) {
    switch event.type {
    case .leftMouseDown, .rightMouseDown, .keyDown, .scrollWheel, .leftMouseDragged:
      journal?.touch()
    default: break
    }
    super.sendEvent(event)
  }
}
@MainActor final class JournalWindowController: NSObject, NSWindowDelegate {
  let session: JournalSession
  let window: NotebookWindow
  private var onClose: () -> Void = {}
  private var timer: Timer?
  init(directory: URL) {
    session = JournalSession(directory: directory)
    let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1100, height: 800)
    window = NotebookWindow(
      contentRect: NSRect(
        x: 0, y: 0, width: min(1150, screen.width - 32), height: min(790, screen.height - 56)),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    super.init()
    window.title = "AXON Journal"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.backgroundColor = NSColor(JInk.navy)
    window.appearance = NSAppearance(named: .aqua)
    window.minSize = NSSize(width: 490, height: 520)
    window.isReleasedWhenClosed = false
    window.isRestorable = false
    window.collectionBehavior = [.fullScreenPrimary]
    window.delegate = self
    window.journal = session
    let host = NSHostingView(rootView: JournalView(j: session))
    host.sizingOptions = []
    window.contentView = host
    window.center()
    session.closeWindow = { [weak self] in self?.window.performClose(nil) }
    session.fullScreen = { [weak self] in self?.window.toggleFullScreen(nil) }
    session.clearEditing = { [weak window] in
      window?.makeFirstResponder(nil)
      window?.undoManager?.removeAllActions()
    }
    let workspace = NSWorkspace.shared.notificationCenter
    for name in [
      NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
      NSWorkspace.sessionDidResignActiveNotification,
    ] {
      workspace.addObserver(self, selector: #selector(secure), name: name, object: nil)
    }
    for name in [
      NSApplication.didResignActiveNotification, NSApplication.willHideNotification,
      NSApplication.willTerminateNotification,
    ] {
      NotificationCenter.default.addObserver(
        self, selector: #selector(secure), name: name, object: nil)
    }
  }
  func present(returning: @escaping () -> Void) {
    if !window.isVisible { onClose = returning }
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      Task { @MainActor in self?.session.expire(Date()) }
    }
  }
  @objc func secure() { session.lock() }
  func windowDidMiniaturize(_ notification: Notification) { secure() }
  func windowWillClose(_ notification: Notification) {
    timer?.invalidate()
    timer = nil
    secure()
    onClose()
    onClose = {}
  }
}
