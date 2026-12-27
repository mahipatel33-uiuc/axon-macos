import AppKit

enum Access {
  static func denial(_ ref: ApplicationReference, _ prefs: UserPreferences) -> String? {
    let url = ref.url
    if ref.app ? !prefs.allowApps : !prefs.allowFiles {
      return "Opening \(ref.app ? "apps":"files") is off. Enable it in Profile → Permissions."
    }
    guard FileManager.default.isReadableFile(atPath: ref.path) else {
      return "Missing or inaccessible: " + url.lastPathComponent
    }
    if ref.app {
      guard Bundle(url: url)?.executableURL != nil else { return "Invalid application." }
    } else if !url.hasDirectoryPath
      && (FileManager.default.isExecutableFile(atPath: ref.path)
        || [
          "command", "sh", "scpt", "workflow", "webloc", "url", "terminal", "tool", "action",
          "shortcut", "automator", "applescript", "alias",
        ].contains(url.pathExtension.lowercased()))
    {
      return "Select a document or folder instead of an executable or shortcut."
    }
    return nil
  }
  static func resolve(_ name: String) -> URL? {
    guard !name.isEmpty, !name.contains("/"), name != ".." else { return nil }
    let ids = [
      "safari": "com.apple.Safari", "finder": "com.apple.finder", "mail": "com.apple.mail",
      "calendar": "com.apple.iCal", "notes": "com.apple.Notes",
    ]
    if let id = ids[name.lowercased()] {
      return NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    }
    for root in [
      "/Applications", "/System/Applications", "/System/Applications/Utilities",
      NSHomeDirectory() + "/Applications",
    ] {
      let url = URL(fileURLWithPath: root).appendingPathComponent(name + ".app")
      if Bundle(url: url)?.executableURL != nil { return url }
    }
    return nil
  }
}
struct Workflow {
  private(set) var token: UUID?
  private var last: UUID?, time = Date.distantPast
  mutating func begin(_ id: UUID, now: Date = Date()) -> UUID? {
    guard token == nil, last != id || now.timeIntervalSince(time) > 2 else { return nil }
    token = UUID()
    last = id
    time = now
    return token
  }
  mutating func cancel() { token = nil }
  func valid(_ id: UUID) -> Bool { token == id }
}
@MainActor extension Companion {
  func launch(_ name: String) {
    guard let url = Access.resolve(name) else {
      log("Application not found. Use a routine to select apps outside Applications.")
      return
    }
    execute([.init(path: url.path)], id: UUID(), ask: true)
  }
  func restore() {
    guard let item = current, let list = item.saved?.resources, !list.isEmpty else {
      tell("Save apps or files with your progress first.")
      return
    }
    preview(
      WorkspaceOffer(id: item.id, title: item.title, reason: "Saved checkpoint", resources: list))
  }
  func run(_ r: WorkspaceRoutine) {
    execute(r.resources, id: r.id, ask: r.confirm, routine: r)
  }
  func cancel() {
    workflow.cancel()
    running = false
    log("Cancelled. Already opened items remain open.")
  }
  func execute(
    _ refs: [ApplicationReference], id: UUID, ask: Bool, routine: WorkspaceRoutine? = nil, success: (() -> Void)? = nil
  ) {
    guard let token = workflow.begin(id) else {
      tell("Workflow already running or just requested.")
      return
    }
    let list = refs.map { $0.path }.joined(separator: "\n")
    if let denial = refs.compactMap({ Access.denial($0, data.preferences) }).first {
      workflow.cancel()
      log(denial)
      return
    }
    if ask && !confirm("Run \(routine?.name ?? "this action")?\n" + list, "Continue") {
      cancel()
      return
    }
    running = true
    panel = nil
    tell("Opening workspace…")
    Task { @MainActor in
      do {
        for ref in refs {
          try await Task.sleep(for: .milliseconds(650))
          guard workflow.valid(token) else { return }
          if let msg = Access.denial(ref, data.preferences) {
            workflow.cancel()
            running = false
            log(msg)
            return
          }
          let config = NSWorkspace.OpenConfiguration()
          config.activates = routine == nil && refs.count == 1
          if ref.app {
            let app = try await NSWorkspace.shared.openApplication(at: ref.url, configuration: config)
            guard !app.isTerminated else { throw CocoaError(.executableNotLoadable) }
          } else {
            _ = try await NSWorkspace.shared.open(ref.url, configuration: config)
          }
        }
        guard workflow.valid(token) else { return }
        running = false
        workflow.cancel()
        if let target = routine?.target, data.tasks.contains(where: { $0.id == target && !$0.done })
        {
          data.select(target, at: Date())
        }
        if let offer = workspace, offer.id == id, data.preferences.personalize,
          data.preferences.retention > 0, data.graph.allows(current?.project)
        {
          if refs == offer.resources { data.graph.accepted[offer.signature, default: 0] += 1 }
          if let date = previewAt {
            observe("workspaceSeconds", value: Date().timeIntervalSince(date))
          }
        }
        workspace = nil
        log("Opened \(refs.count) item\(refs.count==1 ? "":"s").")
        if let success { success(); return }
        if let n = routine?.minutes {
          focusOptions(n)
        } else if routine?.target != nil {
          show(false)
          query = ""
          panel = .notes
        }
      } catch {
        guard workflow.valid(token) else { return }
        workflow.cancel()
        running = false
        log("Couldn’t open an item. " + error.localizedDescription)
      }
    }
  }
}
