import AppKit
import EventKit
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

enum BridgeIssue: LocalizedError {
  case denied, unsupported, empty, large
  var errorDescription: String? {
    switch self {
    case .denied: return "Access unavailable or revoked. Check macOS Privacy & Security."
    case .unsupported: return "Choose a local plain text file, source file or text PDF."
    case .empty: return "No readable text or matching items."
    case .large: return "Select a document under 10 MB."
    }
  }
}
enum ContextBridge {
  static func read(_ url: URL, folder: Bool) throws -> Node {
    guard url.isFileURL, FileManager.default.isReadableFile(atPath: url.path) else {
      throw BridgeIssue.denied
    }
    let values = try url.resourceValues(forKeys: [
      .isDirectoryKey, .fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey, .isUbiquitousItemKey,
    ])
    guard values.isSymbolicLink != true, values.isUbiquitousItem != true else {
      throw BridgeIssue.unsupported
    }
    var body = ""
    if folder {
      guard values.isDirectory == true else { throw BridgeIssue.unsupported }
      body = try FileManager.default.contentsOfDirectory(atPath: url.path).filter {
        !$0.hasPrefix(".")
      }.sorted().prefix(100).joined(separator: "\n")
    } else {
      guard values.isRegularFile == true else { throw BridgeIssue.unsupported }
      guard (values.fileSize ?? Int.max) <= 10_000_000 else { throw BridgeIssue.large }
      if url.pathExtension.lowercased() == "pdf" {
        guard let pdf = PDFDocument(url: url), !pdf.isLocked else { throw BridgeIssue.denied }
        for i in 0..<min(30, pdf.pageCount) where body.count < 24000 {
          body += (pdf.page(at: i)?.string ?? "") + "\n"
        }
      } else {
        guard
          [
            "txt", "text", "md", "swift", "js", "py", "json", "csv", "ts", "c", "cpp", "rs", "java",
            "html", "css",
          ].contains(url.pathExtension.lowercased())
        else { throw BridgeIssue.unsupported }
        body = try String(contentsOf: url, encoding: .utf8)
      }
    }
    guard !body.trim.isEmpty else { throw BridgeIssue.empty }
    return Node(
      title: url.lastPathComponent, text: String(body.prefix(24000)),
      kind: folder ? .resource : .document, source: url.path, scope: folder ? .folders : .files)
  }
  static func systemAllowed(_ scope: Scope) -> Bool {
    switch scope {
    case .calendar: return EKEventStore.authorizationStatus(for: .event) == .fullAccess
    case .reminders: return EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
    default: return true
    }
  }
  @MainActor static func upcoming(_ scope: Scope, prompt:Bool = true) async throws -> [Node] {
    let store = EKEventStore()
    let start = Date()
    let end = Calendar.current.date(byAdding:.day,value:8,to:start)!
    let items: [EKCalendarItem]
    if scope == .calendar {
      if prompt {
        guard try await store.requestFullAccessToEvents() else { throw BridgeIssue.denied }
      } else if !systemAllowed(.calendar) { throw BridgeIssue.denied }
      items = store.events(
        matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
    } else {
      guard try await store.requestFullAccessToReminders() else { throw BridgeIssue.denied }
      let predicate = store.predicateForIncompleteReminders(
        withDueDateStarting: start, ending: end, calendars: nil)
      let reminders: [EKReminder] = await withCheckedContinuation { continuation in
        store.fetchReminders(matching: predicate) { continuation.resume(returning: $0 ?? []) }
      }
      items = reminders
    }
    guard scope == .calendar || !items.isEmpty else { throw BridgeIssue.empty }
    return items.prefix(scope == .calendar ? items.count : 50).map { item in
      let date = (item as? EKEvent)?.startDate ?? (item as? EKReminder)?.dueDateComponents?.date
      return Node(
        title: item.title ?? "Untitled", text: date?.formatted() ?? "", kind: .reminder, scheduled:date, scheduledEnd:(item as? EKEvent)?.endDate,
        source: scope.rawValue + " · " + item.calendar.title + " · " + item.calendarItemIdentifier
          + " · " + (date?.formatted() ?? ""), scope: scope)
    }
  }
}
@MainActor extension Companion {
  func refreshEvents() {
    guard ContextBridge.systemAllowed(.calendar) else { checkSources(); return }
    Task { @MainActor in
      do {
        let events = try await ContextBridge.upcoming(.calendar,prompt:false)
        guard !locked,ContextBridge.systemAllowed(.calendar),data.graph.refreshCalendar == true else {return}
        var graph = data.graph
        if graph.replaceCalendar(events) { data.graph = graph }
        calendarStatus = "Last checked " + Date().formatted(date:.omitted,time:.standard)
      } catch { calendarStatus = "Refresh failed. Check calendar access." }
    }
  }
  func checkSources() {
    var g = data.graph
    let revoked = g.scopes.filter { !ContextBridge.systemAllowed($0) }
    let missing = Set(
      g.nodes.values.filter {
        [Scope.files, .folders].contains($0.scope)
          && !FileManager.default.isReadableFile(atPath: $0.source)
      }.map(\.id))
    guard !revoked.isEmpty || !missing.isEmpty else { return }
    g.scopes.subtract(revoked)
    g.remove(missing)
    data.graph = g
    newNode = nil
    tell("Inaccessible source removed from mapping.")
  }
}
struct ConnectorControls: View {
  @ObservedObject var m: Companion
  @State var project: UUID?
  @State var url = ""
  @State var message = ""
  @State var busy = false
  @State var operation: Task<Void, Never>?
  func accept(_ nodes: [Node], fileScope:Scope? = nil) {
    guard m.data.graph.allows(project) else {
      message = "Choose a nonprivate project."
      return
    }
    var g = m.data.graph
    if busy && fileScope == .calendar {
      let live = Set(nodes.map(\.source))
      let old = g.nodes.values.filter { $0.scope == .calendar && $0.project == project && !live.contains($0.source) }
      g.remove(Set(old.map(\.id)))
      g.scopes.insert(.calendar)
    }
    for var n in nodes {
      n.project = project
      if let old = g.nodes.values.first(where: {
        $0.scope == n.scope && $0.source == n.source && $0.project == project
      }) {
        n.id = old.id
        n.created = old.created
        n.pinned = old.pinned
        n.tags = old.tags
        n.excluded = old.excluded
      }
      g.scopes.insert(n.scope)
      g.put(n)
    }
    m.data.graph = g
    message = "Imported \(nodes.count) local source records."
  }
  func load(_ scope: Scope) {
    var file: URL?
    if scope == .files || scope == .folders {
      let picker = NSOpenPanel()
      picker.canChooseDirectories = scope == .folders
      picker.canChooseFiles = scope == .files
      guard picker.runModal() == .OK, let result = picker.url else { return }
      file = result
    } else if !m.confirm(
      "Read calendar titles and time intervals or up to 50 reminders for the next eight days? macOS requires full access. AXON only reads this selection.",
      "Read once")
    {
      return
    }
    busy = true
    operation = Task { @MainActor in
      defer { busy = false }
      do {
        let items: [Node]
        if let file {
          items = [
            try await Task.detached(priority: .utility) {
              try ContextBridge.read(file, folder: scope == .folders)
            }.value
          ]
        } else {
          items = try await ContextBridge.upcoming(scope)
        }
        guard !Task.isCancelled, ContextBridge.systemAllowed(scope) else { return }
        accept(items,fileScope:scope)
      } catch { message = error.localizedDescription }
    }
  }
  var body: some View {
    DisclosureGroup("Read-only imports") {
      VStack(alignment: .leading, spacing: 10) {
        Text(
          "Local copies only. Up to 24,000 characters or 30 PDF pages. Folders contribute up to 100 immediate names. Saved links are never fetched."
        ).font(.caption)
        ProjectPicker(m: m, selection: $project)
        HStack {
          Button("Text or PDF…") { load(.files) }
          Button("Folder…") { load(.folders) }
          Button("Calendar…") { load(.calendar) }
          Button("Reminders…") { load(.reminders) }
        }.disabled(busy)
        if m.data.graph.scopes.contains(.calendar) {
          Toggle("Refresh Calendar every minute while AXON runs",isOn:Binding(
            get:{m.data.graph.refreshCalendar == true},set:{ on in
              if on && !m.confirm("Keep reading the next eight days of event titles and times into the unassigned library every minute? No Calendar edits.", "Enable") { return }
              m.data.graph.refreshCalendar = on
              m.calendarDue = .distantPast
            }))
          Text("Project imports remain snapshots. " + m.calendarStatus).font(.caption)
        }
        HStack {
          TextField("https://…", text: $url)
          Button("Save URL") {
            guard let u = URL(string: url.trim), ["http", "https"].contains(u.scheme),
              u.host != nil, u.user == nil, u.password == nil
            else {
              message = "Enter an HTTP or HTTPS URL without credentials."
              return
            }
            accept([
              Node(
                title: u.absoluteString, kind: .resource, source: u.absoluteString, scope: .links)
            ])
            url = ""
          }
        }
        ForEach([Scope.files, .folders, .links, .calendar, .reminders], id: \.self) { s in
          if m.data.graph.scopes.contains(s) {
            Button("Revoke " + s.rawValue) {
              if m.confirm("Remove all local imports and related briefs for this source?", "Revoke")
              {
                m.data.graph.scopes.remove(s)
              }
            }.disabled(busy)
          }
        }
        Text(message)
      }.padding(6)
    }.onDisappear { operation?.cancel() }
  }
}

extension KnowledgeGraphStore {
  mutating func replaceCalendar(_ events:[Node]) -> Bool {
    guard scopes.contains(.calendar), refreshCalendar == true,
          events.allSatisfy({$0.scope == .calendar && $0.project == nil}) else { return false }
    let old = nodes.values.filter { $0.scope == .calendar && $0.project == nil }
    let lookup = Dictionary(old.map{($0.source,$0)},uniquingKeysWith:{a,_ in a})
    let sources = Set(events.map(\.source))
    let obsolete = Set(old.filter{!sources.contains($0.source)}.map(\.id))
    remove(obsolete)
    var changed = !obsolete.isEmpty
    var seen = Set<String>()
    for event in events where seen.insert(event.source).inserted {
      var item = lookup[event.source] ?? event
      if lookup[event.source] != nil && item.title == event.title && item.text == event.text &&
         item.scheduled == event.scheduled && item.scheduledEnd == event.scheduledEnd { continue }
      item.title = event.title
      item.text = event.text
      item.scheduled = event.scheduled
      item.scheduledEnd = event.scheduledEnd
      put(item)
      changed = true
    }
    return changed
  }
}
