import Foundation
import Testing

@testable import AXON

@MainActor private func temporaryJournal(_ action: (JournalSession, URL) throws -> Void) throws {
  let dir = URL.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let j = JournalSession(directory: dir)
  try j.create("fixture only passphrase")
  try action(j, dir)
}
@Test @MainActor func journalIsolation() throws {
  try temporaryJournal { j, dir in
    let id = try #require(j.currentID)
    try j.change(id) {
      $0.title = "protected example"
      $0.body = "Private passage"
      $0.tags = "delicate"
      $0.mood = "Personal mood"
      $0.favorite = true
    }
    try j.protect(id, password: "private test phrase")
    #expect(j.entry(id) == nil && j.available().isEmpty)
    #expect(throws: JournalFault.credential) { try j.reveal(id, password: "wrong") }
    #expect(throws: JournalFault.locked) { try j.change(id) { $0.body = "x" } }
    try j.reveal(id, password: "private test phrase")
    #expect(j.entry(id)?.title == "protected example")
    #expect(j.available("protected").isEmpty && j.available(shelf: .favorites).isEmpty)
    let export = String(decoding: try j.exportData(), as: UTF8.self)
    #expect(
      export == "[\n\n]"
        || (try? JSONDecoder().decode([JournalEntry].self, from: Data(export.utf8)))?.isEmpty
          == true
    )
    let disk = String(decoding: try j.backup(), as: UTF8.self)
    #expect(!disk.contains("Private passage") && !disk.contains("test phrase"))
    j.enter(.reflection(id))
    #expect(throws: JournalFault.denied) { try j.reflect(id, mode: .closure, authorized: false) }
    try j.reflect(id, mode: .closure, authorized: true)
    #expect(j.insert?.title == "Closing Reflection")
    #expect(throws: JournalFault.denied) { try j.reflect(id, mode: .closure, authorized: true) }
    j.returnFromInsert()
    try j.change(id) { $0.body += " amended" }
    j.go(0)
    #expect(j.entry(id) == nil && j.insert == nil)
    j.lock()
    #expect(throws: JournalFault.locked) { try j.exportData() }
    let fresh = JournalSession(directory: dir)
    #expect(throws: JournalFault.credential) { try fresh.unlock("wrong") }
    try fresh.unlock("fixture only passphrase")
    #expect(fresh.entry(id) == nil)
    try fresh.reveal(id, password: "private test phrase")
    #expect(fresh.entry(id)?.body == "Private passage amended")
    fresh.expire(Date().addingTimeInterval(301))
    #expect(!fresh.unlocked && fresh.entry(id) == nil && fresh.available().isEmpty)
  }
}
@Test @MainActor func journalLifecycle() throws {
  try temporaryJournal { j, dir in
    let id = try #require(j.currentID)
    try j.change(id) {
      $0.body = "A sample"
      $0.bookmark = true
    }
    try j.setReadOnly(id)
    #expect(throws: JournalFault.readOnly) { try j.change(id) { $0.title = "replacement" } }
    #expect(throws: JournalFault.readOnly) { try j.erase(id) }
    try j.setReadOnly(id)
    let test = try j.add(experiment: true)
    try j.change(test) {
      $0.experiment?.checks.append(TrialCheck(observation: "Quiet desk", outcome: "Finished"))
    }
    #expect(j.available("desk", shelf: .experiments).count == 1)
    #expect(j.available(shelf: .bookmarks, day: Date()).first?.id == id)
    let backup = dir.appending(path: "test.axonj")
    try j.backup().write(to: backup)
    try j.erase(id)
    #expect(j.available().count == 1)
    try j.restore(from: backup, password: "fixture only passphrase")
    #expect(j.available().count == 2)
    try j.eraseJournal(password: "fixture only passphrase")
    #expect(!j.hasFile && !j.unlocked)
  }
}
@Test func journalAnalysis() {
  let e = JournalEntry(
    body:
      "I feel uncertain. I want to study but I need rest. Can I wait? I realized that reading helps."
  )
  let second = JournalEntry(body: "I value reading time.", mood: "content")
  let replay = EvolutionReplay([second, e])
  #expect(replay.themes.contains("reading"))
  #expect(replay.timeline[0].excerpts.contains { $0.heading == "Realization" })
  #expect(JournalIntelligence.reflect(e, mode: .conflict).sections.count == 2)
  #expect(
    JournalIntelligence.reflect(e, mode: .organize).sections.contains {
      $0.heading == "Open questions"
    })
  for mode in ReflectionMode.allCases {
    #expect(!JournalIntelligence.reflect(e, mode: mode).sections.isEmpty)
    #expect(JournalIntelligence.reflect(JournalEntry(body: "I am not safe"), mode: mode).safety)
  }
}
@Test @MainActor func journalExternalChange() throws {
  try temporaryJournal { j, dir in
    let id = try #require(j.currentID)
    let other = JournalSession(directory: dir)
    try other.unlock("fixture only passphrase")
    try j.change(id) { $0.body = "First change" }
    #expect(throws: JournalFault.conflict) { try other.change(id) { $0.body = "Stale edit" } }
    try j.change(id) { $0.body += " after saving" }
    #expect(j.entry(id)?.body == "First change after saving")
  }
}
@Test func journalCommands() {
  #expect(CommandParser().parse("Open Journal") == .journal)
  #expect(CommandParser().parse("Open Safari") == .open("Safari"))
}
private actor JournalProviderFixture: JournalProvider {
  var calls = 0
  func annotate(body: String, mode: ReflectionMode, model: String) async throws -> String {
    calls += 1
    try await Task.sleep(for: .milliseconds(25))
    return "Fixture"
  }
}
@Test @MainActor func oneTimeJournalConsent() async throws {
  let dir = URL.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: dir) }
  let j = JournalSession(directory: dir)
  try j.create("fixture master secret")
  let id = try #require(j.currentID)
  try j.change(id) { $0.body = "A line to consider." }
  try j.protect(id, password: "fixture page secret")
  let provider = JournalProviderFixture()
  #expect(throws: JournalFault.denied) {
    try j.requestModel(id, mode: .vent, model: "test", consent: true, provider: provider)
  }
  try j.reveal(id, password: "fixture page secret")
  j.enter(.reflection(id))
  #expect(throws: JournalFault.denied) {
    try j.requestModel(id, mode: .vent, model: "test", consent: false, provider: provider)
  }
  #expect(await provider.calls == 0)
  try j.requestModel(id, mode: .vent, model: "test", consent: true, provider: provider)
  try await Task.sleep(for: .milliseconds(100))
  #expect(await provider.calls == 1)
  #expect(j.insert?.sections.last?.text == "Fixture")
  #expect(j.entry(id)?.body == "A line to consider.")
  #expect(throws: JournalFault.denied) {
    try j.requestModel(id, mode: .vent, model: "test", consent: true, provider: provider)
  }
  j.returnFromInsert()
  j.enter(.reflection(id))
  try j.requestModel(id, mode: .vent, model: "test", consent: true, provider: provider)
  j.lock()
  try await Task.sleep(for: .milliseconds(75))
  #expect(!j.processing && j.insert == nil && j.entry(id) == nil)
}
@Test func journalProviderMinimization() throws {
  let names = try LocalJournalModel.localNames(
    Data(
      #"{"models":[{"name":"sample","size":9000000},{"name":"remote:cloud","size":8000000},{"name":"remote","remote_host":"external","size":9000000}]}"#
        .utf8))
  #expect(names == ["sample"])
  let payload = try LocalJournalModel.payload(
    body: String(repeating: "a", count: 4000) + "must-not-send", mode: .organize, model: "sample")
  #expect(!String(decoding: payload, as: UTF8.self).contains("must-not-send"))
}

@Test @MainActor func encryptedMemorySelection() throws {
  try temporaryJournal { j,dir in
    let id = try #require(j.currentID), memory = UUID()
    try j.change(id) { $0.body = "one two" }
    #expect(j.share(id,range:NSRange(location:4,length:3),confirmed:true))
    #expect(throws: JournalFault.locked) { try j.linkSelection(to:memory,confirmed:false) }
    try j.linkSelection(to:memory,confirmed:true)
    #expect(j.linkedText(memory) == "two")
    #expect(j.linkedText(UUID()) == nil)
    #expect(try !String(decoding:j.exportData(),as:UTF8.self).contains(memory.uuidString))
    j.lock()
    #expect(j.linkedText(memory) == nil)
    let restored = JournalSession(directory:dir)
    try restored.unlock("fixture only passphrase")
    #expect(restored.linkedText(memory) == "two")
    try restored.change(id){$0.body = "changed"}
    #expect(restored.linkedText(memory) == nil)
  }
}
