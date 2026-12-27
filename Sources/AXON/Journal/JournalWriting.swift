import SwiftUI

private final class PaperScroll: NSScrollView {
  override func tile() {
    super.tile()
    guard let text = documentView as? RuledTextView, contentSize.width > 0 else { return }
    let w = contentSize.width
    text.minSize = NSSize(width: 0, height: contentSize.height)
    if abs(text.frame.width - w) > 0.5 || text.frame.height < contentSize.height {
      text.setFrameSize(NSSize(width: w, height: max(contentSize.height, text.frame.height)))
      text.textContainer?.containerSize = NSSize(width: w, height: CGFloat.greatestFiniteMagnitude)
      text.textContainer?.widthTracksTextView = true
    }
  }
}
private final class RuledTextView: NSTextView {
  var pageID:UUID?
  @objc private func shareSelection(){
    guard let host=window as? NotebookWindow,let id=pageID,let journal=host.journal,
          journal.entry(id)?.body==string,let r=Range(selectedRange(),in:string) else{return}
    let selection=selectedRange()
    let alert=NSAlert()
    alert.messageText="Show this excerpt in Second Brain until you leave or lock the page?"
    alert.informativeText="Only this selection will be searchable in the open library. It is never saved to the graph or sent to AI.\n\n"+String(string[r])
    alert.addButton(withTitle:"Cancel");alert.addButton(withTitle:"Share selection")
    guard alert.runModal() == .alertSecondButtonReturn,journal.entry(id)?.body==string,
          journal.share(id,range:selection,confirmed:true) else{return}
    host.openLibrary?()
  }
  override func menu(for event:NSEvent) -> NSMenu? {
    let menu = super.menu(for:event) ?? NSMenu()
    if let window = window as? NotebookWindow, window.journal?.unlocked == true,
       window.makeTask != nil, selectedRange().length > 0 {
      let item = NSMenuItem(title:"Create AXON task from selection…",action:#selector(createTask),keyEquivalent:"")
      item.target = self
      menu.insertItem(item,at:0)
      let share=NSMenuItem(title:"Share selection with Second Brain…",action:#selector(shareSelection),keyEquivalent:"")
      share.target=self;menu.insertItem(share,at:0)
    }
    return menu
  }
  @objc private func createTask() {
    guard let host = window as? NotebookWindow, host.journal?.unlocked == true,
          let r = Range(selectedRange(),in:string), !String(string[r]).trim.isEmpty else { return }
    let confirm = NSAlert()
    confirm.messageText = "Copy this selection outside the encrypted journal?"
    confirm.informativeText = "Only the selected text will go into a task draft. Saved tasks are stored in AXON’s regular local memory."
    confirm.addButton(withTitle:"Cancel"); confirm.addButton(withTitle:"Create draft")
    guard confirm.runModal() == .alertSecondButtonReturn, host.journal?.unlocked == true,
          let selected = Range(selectedRange(),in:string) else { return }
    host.makeTask?(String(string[selected]).trim)
  }
  var pitch: CGFloat = 32
  let history = UndoManager()
  override var undoManager: UndoManager? { history }
  override func draw(_ dirtyRect: NSRect) {
    let path = NSBezierPath()
    let top = max(0, Int(dirtyRect.minY / pitch))
    for line in top...max(top, Int(dirtyRect.maxY / pitch) + 1) {
      let y = CGFloat(line + 1) * pitch - 1
      path.move(to: NSPoint(x: 0, y: y))
      path.line(to: NSPoint(x: bounds.width, y: y))
    }
    NSColor(JInk.rule).setStroke()
    path.lineWidth = 0.7
    path.stroke()
    super.draw(dirtyRect)
  }
  func style(_ size: Double) {
    let type = NSFont(name: "Baskerville", size: size) ?? NSFont.systemFont(ofSize: size)
    let paragraph = NSMutableParagraphStyle()
    pitch = ceil(size * 1.68)
    paragraph.minimumLineHeight = pitch
    paragraph.maximumLineHeight = pitch
    defaultParagraphStyle = paragraph
    let attributes: [NSAttributedString.Key: Any] = [
      .font: type, .foregroundColor: NSColor(JInk.navy), .paragraphStyle: paragraph,
    ]
    history.disableUndoRegistration()
    textStorage?.setAttributes(
      attributes, range: NSRange(location: 0, length: (string as NSString).length))
    typingAttributes = attributes
    history.enableUndoRegistration()
    needsDisplay = true
  }
}
struct WritingSurface: NSViewRepresentable {
  let pageID:UUID
  @Binding var value: String
  let size: Double
  let readOnly: Bool
  final class Coordinator: NSObject, NSTextViewDelegate {
    var parent: WritingSurface
    var updating = false
    init(_ parent: WritingSurface) { self.parent = parent }
    func textDidChange(_ n: Notification) {
      guard !updating, let text = n.object as? NSTextView else { return }
      parent.value = text.string
    }
  }
  func makeCoordinator() -> Coordinator { Coordinator(self) }
  func makeNSView(context: Context) -> NSScrollView {
    let scroll = PaperScroll()
    scroll.drawsBackground = false
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.scrollerStyle = .overlay
    let text = RuledTextView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
    text.pageID=pageID
    text.delegate = context.coordinator
    text.drawsBackground = false
    text.isRichText = false
    text.importsGraphics = false
    text.isHorizontallyResizable = false
    text.isVerticallyResizable = true
    text.autoresizingMask = [.width]
    text.maxSize = NSSize(
      width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
    text.textContainer?.containerSize = NSSize(width: 100, height: CGFloat.greatestFiniteMagnitude)
    text.textContainer?.widthTracksTextView = true
    text.textContainer?.lineFragmentPadding = 1
    text.textContainerInset = .zero
    text.allowsUndo = true
    text.isContinuousSpellCheckingEnabled = false
    text.isGrammarCheckingEnabled = false
    text.isAutomaticTextCompletionEnabled = false
    text.isAutomaticTextReplacementEnabled = false
    text.isAutomaticDataDetectionEnabled = false
    text.isAutomaticLinkDetectionEnabled = false
    text.isAutomaticSpellingCorrectionEnabled = false
    if #available(macOS 15, *) { text.writingToolsBehavior = .none }
    text.insertionPointColor = NSColor(JInk.pen)
    text.string = value
    text.style(size)
    text.isEditable = !readOnly
    text.setAccessibilityLabel("Journal writing")
    scroll.documentView = text
    return scroll
  }
  func updateNSView(_ view: NSScrollView, context: Context) {
    guard let text = view.documentView as? RuledTextView else { return }
    let changed = context.coordinator.parent.size != size
    context.coordinator.parent = self
    if text.isEditable == readOnly { text.isEditable = !readOnly }
    if text.hasMarkedText() { return }
    context.coordinator.updating = true
    defer { context.coordinator.updating = false }
    if text.string != value {
      text.string = value
      text.history.removeAllActions()
      text.style(size)
    } else if changed {
      text.style(size)
    }
  }
  static func dismantleNSView(_ v: NSScrollView, coordinator: Coordinator) {
    if let text = v.documentView as? RuledTextView {
      text.delegate = nil
      text.string = ""
      text.history.removeAllActions()
    }
  }
}
struct JournalLeaf: View {
  @ObservedObject var j: JournalSession
  let number: Int
  var body: some View {
    if let id = j.id(at: number) {
      if let entry = j.entry(id) {
        VStack(alignment: .leading, spacing: 14) {
          if !j.distractionFree { heading(entry) }
          TextField("Untitled entry", text: j.binding(id, \.title, empty: "")).font(JInk.serif(28))
            .textFieldStyle(.plain).disabled(entry.readOnly).accessibilityLabel("Entry title")
          if entry.experiment != nil {
            ExperimentPage(j: j, id: id)
          } else {
            WritingSurface(
              pageID:id,value: j.binding(id, \.body, empty: ""), size: j.fontSize, readOnly: entry.readOnly
            ).frame(maxWidth: .infinity, maxHeight: .infinity)
          }
          if let saved=entry.reflections,!saved.isEmpty,!j.distractionFree {
            DisclosureGroup("Saved reflections (\(saved.count))") {
              ScrollView {
                ForEach(saved){note in
                  VStack(alignment:.leading,spacing:7){
                    Text(note.mode.rawValue).font(JInk.hand(18))
                    Text(note.date.formatted()+" · "+note.source).font(.caption)
                    ForEach(note.mode.keys,id:\.self){ key in
                      if let value=note.fields[key]?.trim.nonEmpty {Text(key).bold();Text(value).font(JInk.serif(17))}
                    }
                    if !note.dialogue.isEmpty {Text(note.dialogue)}
                    if j.reflectionEnabled {
                      Button("Continue reflecting") {
                        var copy=note
                        copy.id=UUID()
                        j.enter(.reflection(id))
                        if j.screen == .reflection(id),j.entry(id) != nil {j.draftReflection=copy}
                      }
                    }
                    Button("Delete reflection"){
                      let alert=NSAlert()
                      alert.messageText="Delete this saved reflection and replies?"
                      alert.addButton(withTitle:"Cancel");alert.addButton(withTitle:"Delete")
                      if alert.runModal() == .alertSecondButtonReturn { j.attempt{try j.change(id){$0.reflections?.removeAll{$0.id==note.id}}} }
                    }.disabled(entry.readOnly)
                    Divider()
                  }.frame(maxWidth:.infinity,alignment:.leading)
                }
              }.frame(maxHeight:160)
            }
          }
          if !j.distractionFree { footer(entry) }
        }.padding(.horizontal, 32).padding(.vertical, 23).frame(
          maxWidth: .infinity, maxHeight: .infinity
        ).id(id)
          .overlay(alignment: .topTrailing) {
            if entry.bookmark {
              PageRibbon().fill(JInk.turquoise).frame(width: 16, height: 42).offset(x: -12)
                .accessibilityLabel("Bookmarked")
            }
          }
      } else {
        VStack(spacing: 16) {
          Image(systemName: "lock").font(.system(size: 24))
          Text("Private page").font(JInk.serif(25))
          Button("Unlock page") { j.dialog = .unlock(id) }.buttonStyle(JournalButton(filled: false))
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    } else {
      VStack(spacing: 14) {
        Mark().fill(JInk.turquoise, style: .init(eoFill: true)).frame(width: 32, height: 32)
        Button("Start a new page") { j.attempt { try j.add() } }.buttonStyle(
          JournalButton(filled: false))
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
  func heading(_ e: JournalEntry) -> some View {
    HStack(spacing: 4) {
      Text(e.created.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year()))
        .font(JInk.hand(17)).foregroundStyle(JInk.secondary).lineLimit(1).minimumScaleFactor(0.7)
      Spacer()
      JIcon(e.favorite ? "star.fill" : "star", "Favorite") {
        j.attempt { try j.change(e.id) { $0.favorite.toggle() } }
      }.disabled(e.readOnly)
      JIcon(e.bookmark ? "bookmark.fill" : "bookmark", "Bookmark") {
        j.attempt { try j.change(e.id) { $0.bookmark.toggle() } }
      }.disabled(e.readOnly)
      JIcon(
        j.protected(e.id) ? "lock.open.fill" : "lock",
        j.protected(e.id) ? "Relock now" : "Lock page"
      ) {
        if j.protected(e.id) { j.relock() } else { j.dialog = .protect(e.id) }
      }
      Menu {
        Button(e.readOnly ? "Allow editing" : "Make read-only") {
          j.attempt { try j.setReadOnly(e.id) }
        }
        if j.protected(e.id) { Button("Remove page password…") { j.dialog = .removeLock(e.id) } }
        Text("Created " + e.created.formatted())
        Text("Changed " + e.modified.formatted())
        Button("Delete page…", role: .destructive) { j.dialog = .erase(e.id) }.disabled(e.readOnly)
      } label: {
        Image(systemName: "ellipsis.circle")
      }.menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Page options")
    }
  }
  func footer(_ e: JournalEntry) -> some View {
    VStack(spacing: 12) {
      HStack(spacing: 12) {
        Image(systemName: "tag")
        TextField("Tags", text: j.binding(e.id, \.tags, empty: "")).accessibilityLabel(
          "Optional tags")
        Image(systemName: "face.smiling")
        TextField("Mood", text: j.binding(e.id, \.mood, empty: "")).accessibilityLabel(
          "Optional mood")
      }.textFieldStyle(.plain).foregroundStyle(JInk.secondary).disabled(e.readOnly)
      HStack {
        Text("—  \(number+1)  —").font(JInk.serif(16)).foregroundStyle(JInk.secondary)
        if e.readOnly { Text("Read-only").font(.caption) }
        Spacer()
        Button("Reflect") { j.enter(.reflection(e.id)) }.buttonStyle(JournalButton())
      }
    }
  }
}
struct ExperimentPage: View {
  @ObservedObject var j: JournalSession
  let id: UUID
  var trial: PersonalTrial { j.entry(id)?.experiment ?? PersonalTrial() }
  func bind<T>(_ path: WritableKeyPath<PersonalTrial, T>) -> Binding<T> {
    Binding(
      get: { trial[keyPath: path] },
      set: { v in j.attempt { try j.change(id) { $0.experiment?[keyPath: path] = v } } })
  }
  func check(_ idOfCheck: UUID, _ path: WritableKeyPath<TrialCheck, String>) -> Binding<String> {
    Binding(
      get: { trial.checks.first { $0.id == idOfCheck }?[keyPath: path] ?? "" },
      set: { v in
        guard let i = trial.checks.firstIndex(where: { $0.id == idOfCheck }) else { return }
        j.attempt { try j.change(id) { $0.experiment?.checks[i][keyPath: path] = v } }
      })
  }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        Text("Personal experiment").font(JInk.hand(20))
        Text(
          "Choose a small, safe routine change. These observations are personal and can’t establish cause or guide treatment."
        ).font(.caption).foregroundStyle(JInk.secondary)
        DatePicker("Start", selection: bind(\.start), in: ...trial.end, displayedComponents: .date)
        DatePicker("End", selection: bind(\.end), in: trial.start..., displayedComponents: .date)
        TextField("What I want to try", text: bind(\.plan), axis: .vertical)
        TextField("Before · What do I notice?", text: bind(\.before), axis: .vertical)
        ForEach(trial.checks) { c in
          HStack {
            Text(c.date.formatted(date: .abbreviated, time: .shortened)).font(.caption)
            Spacer()
            Button("Remove") {
              j.attempt { try j.change(id) { $0.experiment?.checks.removeAll { $0.id == c.id } } }
            }
          }
          TextField("Observation", text: check(c.id, \.observation), axis: .vertical)
          TextField("How it went", text: check(c.id, \.outcome), axis: .vertical)
        }
        Button("Add check-in") {
          j.attempt { try j.change(id) { $0.experiment?.checks.append(TrialCheck()) } }
        }
        TextField("After · What changed for me?", text: bind(\.after), axis: .vertical)
        TextField("Other notes", text: j.binding(id, \.body, empty: ""), axis: .vertical)
      }.padding(4).textFieldStyle(.roundedBorder).disabled(j.entry(id)?.readOnly != false)
    }
  }
}
