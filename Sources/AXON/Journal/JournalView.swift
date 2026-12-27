import SwiftUI

struct JournalView: View {
  @ObservedObject var j: JournalSession
  @Environment(\.accessibilityReduceMotion) var reduced
  @State private var turnAngle = 0.0
  @State private var direction = 1
  @State private var turning = false
  var body: some View {
    GeometryReader { g in
      let facing = g.size.width >= 870
      VStack(spacing: 0) {
        header(g.size.width)
        if !j.warning.isEmpty {
          Text(j.warning).foregroundStyle(Color(0x8A2633)).padding(8).accessibilityLabel(
            "Error, " + j.warning)
        }
        Group {
          if let dialog = j.dialog {
            JournalAuthentication(j: j, dialog: dialog).id(dialog.id)
          } else {
            switch j.screen {
            case .cover: JournalCover(j: j)
            case .credentials: JournalAuthentication(j: j, dialog: nil)
            case .writing: writing(facing)
            case .library: JournalLibrary(j: j)
            case .preferences: JournalPreferences(j: j)
            case .replay: ReplayView(j: j, facing: facing)
            case .reflection(let id): ReflectionChoice(j: j, id: id)
            case .insert: InsertView(j: j, facing: facing)
            }
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).id(j.epoch)
      }.background(JInk.ice).foregroundStyle(JInk.navy).tint(JInk.pen).preferredColorScheme(.light)
        .onExitCommand {
          if j.dialog != nil {
            j.dialog = nil
            j.warning = ""
          } else if j.distractionFree {
            j.distractionFree = false
          } else if j.unlocked && j.screen != .writing {
            j.go(j.index)
          } else {
            j.close()
          }
        }
    }.privacySensitive()
  }
  func header(_ width: CGFloat) -> some View {
    HStack(spacing: 13) {
      Mark().fill(JInk.turquoise, style: .init(eoFill: true)).frame(width: 28, height: 28)
      if width > 580 { Text("AXON").font(.system(size: 16, weight: .medium)).tracking(2.2) }
      if width > 730 || !j.unlocked { Text("Journal").font(JInk.serif(22)) }
      Spacer()
      if j.unlocked && j.dialog == nil {
        if j.screen != .writing {
          Button("Back to journal") { j.go(j.index) }
        } else if j.distractionFree {
          Button("Show controls") { j.distractionFree = false }
        } else {
          Button {
            j.enter(.library)
          } label: {
            Label("Pages", systemImage: "books.vertical")
          }
          Button {
            j.enter(.replay)
          } label: {
            Label("Replay", systemImage: "clock.arrow.circlepath")
          }
          Menu {
            Button("New page") { j.attempt { try j.add() } }.keyboardShortcut("n")
            Button("New personal experiment") { j.attempt { try j.add(experiment: true) } }
            Button("Experiment history") {
              j.shelf = .experiments
              j.enter(.library)
            }
            Divider()
            Button("Distraction-free writing") { j.distractionFree = true }
            Button("Full screen") { j.fullScreen() }
            Button("Journal settings and backup") { j.enter(.preferences) }
          } label: {
            Image(systemName: "ellipsis.circle").font(.title3)
          }.menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Journal menu")
        }
        JIcon("lock", "Lock journal") { j.lock() }
        Divider().frame(height: 22).overlay(Color.white.opacity(0.3))
      }
      if width > 620 || !j.unlocked {
        Button("Close Journal") { j.close() }
      } else {
        JIcon("xmark", "Close journal") { j.close() }
      }
    }.buttonStyle(.plain).foregroundStyle(.white).tint(JInk.turquoise)
      .padding(.horizontal, 24).frame(height: 54).background(JInk.navy.ignoresSafeArea(edges: .top))
  }
  func writing(_ facing: Bool) -> some View {
    let base = facing ? (j.index / 2) * 2 : j.index
    let stride = facing ? 2 : 1
    return VStack(spacing: 0) {
      Spread(facing: facing) {
        JournalLeaf(j: j, number: base)
      } right: {
        JournalLeaf(j: j, number: base + 1)
      }.overlay {
        if turning && facing && !reduced {
          GeometryReader { g in
            PaperTexture()
              .overlay {
                LinearGradient(
                  colors: [JInk.rule.opacity(0.55), .clear], startPoint: .leading,
                  endPoint: .trailing)
              }
              .frame(width: g.size.width / 2)
              .shadow(color: JInk.navy.opacity(0.15), radius: 8)
              .rotation3DEffect(
                .degrees(turnAngle), axis: (x: 0, y: 1, z: 0),
                anchor: direction == 1 ? .leading : .trailing, perspective: 0.35
              )
              .offset(x: direction == 1 ? g.size.width / 2 : 0)
              .opacity(turning ? 0.75 : 0)
          }.allowsHitTesting(false).accessibilityHidden(true)
        }
      }.padding(.horizontal, facing ? 44 : 26).padding(.top, 28).padding(.bottom, 24)
      HStack(spacing: 12) {
        JIcon("chevron.left", "Previous pages") { turn(base - stride) }.disabled(base == 0)
        Text(
          j.count == 0
            ? "No pages"
            : "\(base+1)" + (facing && base + 1 < j.count ? "–\(base+2)" : "") + " of \(j.count)"
        ).monospacedDigit()
        JIcon("chevron.right", "Next pages") { turn(base + stride) }.disabled(
          base + stride >= j.count)
        Spacer()
        if !j.distractionFree {
          if facing { Text(j.status).font(.caption).foregroundStyle(JInk.secondary) }
          JIcon("textformat.size.smaller", "Decrease font") {
            j.attempt { try j.configure(size: j.fontSize - 1) }
          }.disabled(j.fontSize <= 14)
          JIcon("textformat.size.larger", "Increase font") {
            j.attempt { try j.configure(size: j.fontSize + 1) }
          }.disabled(j.fontSize >= 30)
          JIcon("arrow.up.left.and.arrow.down.right", "Toggle full screen") { j.fullScreen() }
          Button {
            j.attempt { try j.add() }
          } label: {
            Label("New page", systemImage: "plus")
          }.buttonStyle(JournalButton())
        }
      }.padding(.horizontal, facing ? 44 : 26).padding(.bottom, 14)
    }
  }
  func turn(_ page: Int) {
    guard !turning else { return }
    direction = page > j.index ? 1 : -1
    j.go(page)
    guard !reduced else { return }
    turnAngle = 0
    turning = true
    DispatchQueue.main.async {
      withAnimation(.easeInOut(duration: 0.28)) { turnAngle = Double(direction) * (-179) }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { turning = false }
    }
  }
}
struct PaperPanel<Content: View>: View {
  let title: String
  @ViewBuilder let content: () -> Content
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 17) {
        Text(title).font(JInk.serif(32))
        Divider()
        content()
      }.padding(30).frame(maxWidth: 710, alignment: .leading).background(PaperTexture()).modifier(
        PaperStack()
      ).padding(32)
    }
  }
}
struct JournalAuthentication: View {
  @ObservedObject var j: JournalSession
  let dialog: JournalDialog?
  @State private var password = ""
  @State private var confirm = ""
  @FocusState private var focused: Bool
  var setup: Bool {
    if case .protect = dialog { return true }
    return dialog == nil && !j.hasFile
  }
  var title: String {
    switch dialog {
    case .protect: return "Lock page"
    case .unlock: return "Unlock page"
    case .removeLock: return "Remove page password"
    case .erase: return "Delete this page permanently?"
    case .deleteBook: return "Delete this journal permanently?"
    case .restore: return "Restore encrypted backup"
    case nil: return setup ? "Create your journal" : "Unlock your journal"
    }
  }
  var deleting: Bool {
    if case .erase = dialog { return true }
    return false
  }
  var body: some View {
    PaperPanel(title: title) {
      if deleting {
        Text(
          "This removes the entry and its check-ins. Earlier backups and exported copies are unaffected."
        )
      } else {
        if setup {
          Text(
            "Use a unique password of at least 12 characters. Store it somewhere safe. AXON can’t recover a forgotten password, even from an encrypted backup."
          )
          if dialog != nil {
            Text(
              "This page gets a separate password. Existing backups keep their previous protection."
            )
          }
        }
        if case .restore = dialog {
          Text(
            "Enter the backup’s journal password. Restoring replaces this notebook. Save a backup of current entries first."
          )
        }
        if case .removeLock = dialog {
          Text("This page will be searchable and included in plain exports after you confirm.")
        }
        if case .deleteBook = dialog {
          Text(
            "This removes every entry, including pages with separate passwords. External copies and backups remain. Enter your journal password to confirm."
          )
        }
        SecureField(
          dialog == nil || dialog == .deleteBook ? "Journal password" : "Password", text: $password
        ).focused($focused).onSubmit { if !setup { submit() } }
        if setup { SecureField("Confirm password", text: $confirm).onSubmit(submit) }
      }
      HStack {
        Button(actionTitle) { submit() }.buttonStyle(JournalButton()).disabled(
          !deleting && (password.isEmpty || (setup && confirm.isEmpty)))
        Button("Cancel") {
          password = ""
          confirm = ""
          j.warning = ""
          if dialog == nil { j.lock() } else { j.dialog = nil }
        }
      }
      if dialog == nil && setup {
        Button("Restore an encrypted backup…") { j.chooseBackup() }.buttonStyle(.plain)
          .foregroundStyle(JInk.pen)
      }
    }.frame(maxWidth: 570).textFieldStyle(.roundedBorder).onAppear { focused = true }
  }
  var actionTitle: String {
    switch dialog {
    case nil: return setup ? "Create and open" : "Open journal"
    case .deleteBook, .erase: return "Permanently delete"
    case .restore: return "Replace from backup"
    default: return title
    }
  }
  func submit() {
    guard !setup || password == confirm else {
      j.warning = "The two passwords don’t match."
      return
    }
    defer {
      password = ""
      confirm = ""
    }
    j.attempt {
      switch dialog {
      case nil: if j.hasFile { try j.unlock(password) } else { try j.create(password) }
      case .protect(let id): try j.protect(id, password: password)
      case .unlock(let id): try j.reveal(id, password: password)
      case .removeLock(let id): try j.reveal(id, password: password, removeProtection: true)
      case .erase(let id): try j.erase(id)
      case .deleteBook: try j.eraseJournal(password: password)
      case .restore(let url): try j.restore(from: url, password: password)
      }
      j.dialog = nil
    }
  }
}
struct JournalLibrary: View {
  @ObservedObject var j: JournalSession
  var body: some View {
    PaperPanel(title: "Your pages") {
      TextField("Search titles, tags, moods and writing", text: $j.search).textFieldStyle(
        .roundedBorder)
      Picker("Show", selection: $j.shelf) {
        ForEach(JournalShelf.allCases, id: \.self) { s in Text(s.rawValue).tag(s) }
      }.pickerStyle(.segmented).labelsHidden()
      HStack {
        Toggle(
          "Filter by date", isOn: Binding(get: { j.day != nil }, set: { j.day = $0 ? Date() : nil })
        )
        if j.day != nil {
          DatePicker(
            "Day", selection: Binding(get: { j.day ?? Date() }, set: { j.day = $0 }),
            displayedComponents: .date
          ).labelsHidden()
        }
      }
      Text("Pages with a separate password are always hidden here.").font(.caption)
      let matches = j.available(j.search, shelf: j.shelf, day: j.day)
      if matches.isEmpty { Text("No matching pages.") }
      ForEach(matches.reversed()) { e in
        Button {
          j.go(j.pageNumber(e.id) - 1)
        } label: {
          HStack {
            VStack(alignment: .leading, spacing: 5) {
              Text(e.label).font(JInk.serif(22))
              Text(e.created.formatted()).foregroundStyle(JInk.secondary)
            }
            Spacer()
            if e.bookmark { Image(systemName: "bookmark.fill") }
            if e.favorite { Image(systemName: "star.fill") }
            Text("p. \(j.pageNumber(e.id))")
          }.contentShape(Rectangle())
        }.buttonStyle(.plain)
        Divider()
      }
    }
  }
}
struct JournalPreferences: View {
  @ObservedObject var j: JournalSession
  var body: some View {
    PaperPanel(title: "Privacy and backup") {
      Stepper(
        "Lock after \(j.idleMinutes) minutes of inactivity",
        value: Binding(
          get: { j.idleMinutes }, set: { v in j.attempt { try j.configure(timeout: v) } }),
        in: 1...60)
      Text(
        "The journal also locks when you leave AXON, minimize or close this window, or your Mac sleeps."
      )
      Text(
        "Pages stay on this Mac until you delete them. AXON’s assistant, history and general export have no access. There is no automatic cloud sync."
      )
      Button("Save encrypted backup…") { j.writeCopy(encrypted: true) }.buttonStyle(JournalButton())
      Text("Includes pages with separate passwords. Keep both the journal and page passwords.")
      Button("Restore backup…") { j.chooseBackup() }
      Button("Export unprotected pages as readable JSON…") { j.writeCopy(encrypted: false) }
      Text(
        "Plain exports include titles, mood and check-ins for unprotected pages. Anyone with the file can read them."
      )
      Text(j.status).foregroundStyle(JInk.pen)
      Divider()
      Button("Permanently delete journal…", role: .destructive) { j.dialog = .deleteBook }
    }
  }
}
@MainActor extension JournalSession {
  func chooseBackup() {
    let p = NSOpenPanel()
    p.allowsMultipleSelection = false
    p.canChooseDirectories = false
    if p.runModal() == .OK, let url = p.url { dialog = .restore(url) }
  }
  func writeCopy(encrypted: Bool) {
    let p = NSSavePanel()
    p.nameFieldStringValue = encrypted ? "Journal.axonj" : "Readable Journal.json"
    if p.runModal() == .OK, let url = p.url {
      attempt {
        guard
          url.resolvingSymlinksInPath().standardizedFileURL
            != vault.url.resolvingSymlinksInPath().standardizedFileURL
        else { throw JournalFault.conflict }
        let data = try encrypted ? backup() : exportData()
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        status = encrypted ? "Backup saved." : "Plain export saved."
      }
    }
  }
}
