import CryptoKit
import SwiftUI

@MainActor final class JournalSession: ObservableObject {
  let vault: JournalVault
  private var key: SymmetricKey?
  private var salt = Data()
  private var diskVersion: Data?
  private var opened: (entry: JournalEntry, key: SymmetricKey)?
  private var book = Notebook()
  private var activity = Date()
  @Published private(set) var revision = 0
  @Published private(set) var epoch = UUID()
  @Published private(set) var screen: JournalScreen = .cover
  @Published private(set) var index = 0
  @Published var dialog: JournalDialog?
  @Published var warning = ""
  @Published var status = ""
  @Published var shelf: JournalShelf = .all
  @Published var search = ""
  @Published var day: Date?
  @Published var distractionFree = false
  @Published var processing = false
  @Published var reflectionEnabled = !UserDefaults.standard.bool(forKey:"journalAIOff") {
    didSet {
      UserDefaults.standard.set(!reflectionEnabled,forKey:"journalAIOff")
      if !reflectionEnabled { cancelModel(); draftReflection=nil }
    }
  }
  @Published var draftReflection: ReflectionNote?
  var offerAction: ((ReflectionAction,String)->Void)?
  var requestID: UUID?
  var requestTask: Task<Void, Never>?
  func showSupport(_ id:UUID,_ content:ReflectionInsert) {
    guard screen == .reflection(id), content.safety else{return}
    insert=content
    screen = .insert(id)
  }
  func finishModel(_ id: UUID, draft: ReflectionInsert, annotation: String) {
    var result = draft
    result.sections.append(Annotation("Model suggestion · Check for mistakes", annotation))
    insert = result
    screen = .insert(id)
  }
  @Published var insert: ReflectionInsert?
  var closeWindow: () -> Void = {}
  var fullScreen: () -> Void = {}
  var clearEditing: () -> Void = {}
  init(directory: URL) { vault = JournalVault(url: directory.appending(path: "notebook.axonj")) }
  var unlocked: Bool { key != nil }
  var count: Int { unlocked ? book.pages.count : 0 }
  var fontSize: Double { book.fontSize }
  var idleMinutes: Int { book.idleMinutes }
  private var grant:(UUID,NSRange,UUID,Int)?
  @Published private(set) var sharing=false
  func share(_ id:UUID,range:NSRange,confirmed:Bool)->Bool {
    guard confirmed,let body=entry(id)?.body,let r=Range(range,in:body),!body[r].isEmpty else{return false}
    grant=(id,range,epoch,revision)
    sharing=true
    return true
  }
  func excerpt(matching query:String)->String? {
    guard sharing,let (id,range,token,version)=grant,token==epoch,version==revision,
          let body=entry(id)?.body,let r=Range(range,in:body) else{return nil}
    let text=String(body[r])
    return query.trim.isEmpty || text.localizedCaseInsensitiveContains(query.trim) ? text:nil
  }
  func linkSelection(to memory:UUID, confirmed:Bool) throws {
    guard confirmed, let (id,range,_,_) = grant, id == currentID, excerpt(matching:"") != nil else {throw JournalFault.locked}
    try change(id) { $0.memoryRange = range; $0.linkedMemory = memory }
    revokeExcerpt()
  }
  func linkedText(_ memory:UUID) -> String? {
    guard let id = currentID, let page = entry(id), page.linkedMemory == memory,
          let range = page.memoryRange, let selection = Range(range,in:page.body) else {return nil}
    return String(page.body[selection])
  }
  func unlinkSelection() throws {
    guard let id = currentID else {throw JournalFault.locked}
    try change(id) { $0.memoryRange = nil; $0.linkedMemory = nil }
  }
  func revokeExcerpt(){grant=nil;sharing=false}
  var currentID: UUID? { id(at: index) }
  var hasFile: Bool { vault.exists }
  private func version() -> Data? { try? Data(contentsOf: vault.url) }
  func id(at i: Int) -> UUID? {
    unlocked && book.pages.indices.contains(i) ? book.pages[i].id : nil
  }
  func protected(_ id: UUID) -> Bool {
    unlocked && book.pages.contains { $0.id == id && $0.plain == nil }
  }
  func entry(_ id: UUID) -> JournalEntry? {
    guard unlocked else { return nil }
    if let active = opened?.entry, active.id == id { return active }
    return book.pages.first { $0.id == id }?.plain
  }
  func pageNumber(_ id: UUID) -> Int { (book.pages.firstIndex { $0.id == id } ?? 0) + 1 }
  func begin() {
    guard !unlocked else { return }
    warning = ""
    screen = .credentials
  }
  func touch(_ date: Date = Date()) { activity = date }
  func expire(_ now: Date) {
    if unlocked && now.timeIntervalSince(activity) >= Double(idleMinutes * 60) { lock() }
  }
  func create(_ password: String) throws {
    guard !hasFile, !unlocked else { throw JournalFault.conflict }
    guard password.count >= 12 else { throw JournalFault.weak }
    let salt = try JournalEnvelope.saltBytes()
    let key = try JournalEnvelope.derive(password, salt: salt)
    var initial = Notebook()
    initial.pages = [PageRecord(JournalEntry())]
    try vault.save(initial, key: key, salt: salt)
    activate(initial, key, salt)
  }
  func unlock(_ password: String) throws {
    guard !unlocked else { return }
    let (book, key, salt) = try vault.load(password: password)
    activate(book, key, salt)
  }
  private func activate(_ loaded: Notebook, _ key: SymmetricKey, _ salt: Data) {
    self.key = key
    self.salt = salt
    book = loaded
    diskVersion = version()
    index = max(0, count - 1)
    screen = .writing
    warning = ""
    status = ""
    touch()
    revision += 1
  }
  private func commit(_ next: Notebook) throws {
    guard let key else { throw JournalFault.locked }
    guard let previous = diskVersion, previous == version() else { throw JournalFault.conflict }
    try vault.save(next, key: key, salt: salt)
    diskVersion = version()
    book = next
    revision += 1
    touch()
    status = "Saved locally"
  }
  func attempt(_ operation: () throws -> Void) {
    do {
      warning = ""
      try operation()
    } catch let issue as ReflectionIssue {
      warning=issue.localizedDescription
    } catch let issue as JournalFault {
      warning = issue.localizedDescription
      status = ""
    } catch {
      warning = "The operation couldn’t finish. Check the file and permissions."
      status = ""
    }
  }
  func lock() {
    draftReflection=nil
    revokeExcerpt()
    cancelModel()
    clearEditing()
    diskVersion = nil
    key = nil
    salt = Data()
    opened = nil
    book = Notebook()
    index = 0
    epoch = UUID()
    insert = nil
    dialog = nil
    screen = .cover
    warning = ""
    status = ""
    shelf = .all
    search = ""
    day = nil
    distractionFree = false
    revision += 1
  }
  func close() {
    lock()
    closeWindow()
  }
  func relock() {
    draftReflection=nil
    revokeExcerpt()
    cancelModel()
    clearEditing()
    opened = nil
    insert = nil
    epoch = UUID()
    dialog = nil
    search = ""
    day = nil
    revision += 1
  }
  func go(_ page: Int) {
    guard unlocked else { return }
    relock()
    index = min(max(0, page), max(0, count - 1))
    screen = .writing
    touch()
  }
  func enter(_ target: JournalScreen) {
    guard unlocked else { return }
    switch target {
    case .reflection(let id): guard entry(id) != nil else { return }; cancelModel();draftReflection=nil
    case .insert: return
    default: relock()
    }
    screen = target
    touch()
  }
  func returnFromInsert() {
    draftReflection=nil
    cancelModel()
    insert = nil
    screen = .writing
  }
  @discardableResult func add(experiment: Bool = false) throws -> UUID {
    let entry = JournalEntry(experiment: experiment ? PersonalTrial() : nil)
    var next = book
    next.pages.append(PageRecord(entry))
    try commit(next)
    go(count - 1)
    return entry.id
  }
  func change(_ id: UUID, _ edit: (inout JournalEntry) -> Void) throws {
    guard let i = book.pages.firstIndex(where: { $0.id == id }), var e = entry(id) else {
      throw JournalFault.locked
    }
    guard !e.readOnly else { throw JournalFault.readOnly }
    let previous = e.body
    edit(&e)
    if previous != e.body { draftReflection=nil; cancelModel(); e.memoryRange = nil; e.linkedMemory = nil }
    guard e.id == id else { throw JournalFault.invalid }
    try save(e, i)
  }
  func setReadOnly(_ id: UUID) throws {
    guard let i = book.pages.firstIndex(where: { $0.id == id }), var e = entry(id) else {
      throw JournalFault.locked
    }
    e.readOnly.toggle()
    try save(e, i)
  }
  private func save(_ e: JournalEntry, _ i: Int) throws {
    var e = e
    e.modified = Date()
    var next = book
    if let active = opened, active.entry.id == e.id,
      case .protected(let envelope) = next.pages[i].value
    {
      let box = try JournalEnvelope.wrap(
        e, key: active.key, salt: envelope.salt, context: next.pages[i].scope)
      next.pages[i].value = .protected(box)
      try commit(next)
      opened = (e, active.key)
    } else {
      guard next.pages[i].plain != nil else { throw JournalFault.locked }
      next.pages[i].value = .plain(e)
      try commit(next)
    }
  }
  func binding<T>(_ id: UUID, _ path: WritableKeyPath<JournalEntry, T>, empty: T) -> Binding<T> {
    Binding(
      get: { self.entry(id)?[keyPath: path] ?? empty },
      set: { value in self.attempt { try self.change(id) { $0[keyPath: path] = value } } })
  }
  func configure(size: Double? = nil, timeout: Int? = nil) throws {
    var next = book
    if let size { next.fontSize = min(30, max(14, size)) }
    if let timeout { next.idleMinutes = min(60, max(1, timeout)) }
    try commit(next)
  }
  func protect(_ id: UUID, password: String) throws {
    guard let i = book.pages.firstIndex(where: { $0.id == id }), let e = book.pages[i].plain else {
      throw JournalFault.locked
    }
    guard password.count >= 12 else { throw JournalFault.weak }
    let salt = try JournalEnvelope.saltBytes()
    let pageKey = try JournalEnvelope.derive(password, salt: salt)
    var next = book
    let box = try JournalEnvelope.wrap(e, key: pageKey, salt: salt, context: book.pages[i].scope)
    next.pages[i].value = .protected(box)
    try commit(next)
    go(i)
  }
  func reveal(_ id: UUID, password: String, removeProtection: Bool = false) throws {
    guard unlocked, let i = book.pages.firstIndex(where: { $0.id == id }),
      case .protected(let envelope) = book.pages[i].value
    else { throw JournalFault.locked }
    let (e, pageKey) = try envelope.open(
      JournalEntry.self, password: password, context: book.pages[i].scope)
    guard e.id == id else { throw JournalFault.invalid }
    if removeProtection {
      var next = book
      next.pages[i].value = .plain(e)
      try commit(next)
      go(i)
    } else {
      go(i)
      opened = (e, pageKey)
      revision += 1
    }
  }
  func erase(_ id: UUID) throws {
    guard let e = entry(id), let i = book.pages.firstIndex(where: { $0.id == id }) else {
      throw JournalFault.locked
    }
    guard !e.readOnly else { throw JournalFault.readOnly }
    var next = book
    next.pages.remove(at: i)
    try commit(next)
    go(min(i, count - 1))
  }
  func eraseJournal(password: String) throws {
    guard unlocked else { throw JournalFault.locked }
    _ = try vault.load(password: password)
    try FileManager.default.removeItem(at: vault.url)
    lock()
  }
  // Protected records stay out of every bulk operation, even during a temporary reveal.
  func available(_ query: String = "", shelf: JournalShelf = .all, day: Date? = nil)
    -> [JournalEntry]
  {
    guard unlocked else { return [] }
    return book.pages.compactMap(\.plain).filter { e in
      if let day, !Calendar.current.isDate(e.created, inSameDayAs: day) { return false }
      switch shelf {
      case .all: break
      case .favorites: if !e.favorite { return false }
      case .bookmarks: if !e.bookmark { return false }
      case .experiments: if e.experiment == nil { return false }
      }
      return query.isEmpty || e.searchable.localizedCaseInsensitiveContains(query)
    }
  }
  func exportData() throws -> Data {
    guard unlocked else { throw JournalFault.locked }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601
    return try encoder.encode(available().map { item in
      var copy = item
      copy.reflections = nil
      copy.memoryRange = nil
      copy.linkedMemory = nil
      return copy
    })
  }
  func backup() throws -> Data {
    guard unlocked else { throw JournalFault.locked }
    return try Data(contentsOf: vault.url)
  }
  func restore(from source: URL, password: String) throws {
    guard !hasFile || unlocked else { throw JournalFault.locked }
    let (loaded, key, salt) = try vault.load(password: password, source: source)
    try vault.save(loaded, key: key, salt: salt)
    lock()
    activate(loaded, key, salt)
  }
  func reflect(_ id: UUID, mode: ReflectionMode, authorized: Bool) throws {
    guard !processing, authorized, screen == .reflection(id), let e = entry(id) else {
      throw JournalFault.denied
    }
    insert = JournalIntelligence.reflect(e, mode: mode)
    screen = .insert(id)
  }
}
