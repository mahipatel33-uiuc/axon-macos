import Foundation

struct LocalStore {
  let url: URL
  init(_ directory: URL = URL.applicationSupportDirectory.appending(path: "AXON.local")) {
    url = directory.appending(path: "memory-v1.json")
  }
  func load() throws -> Memory {
    guard FileManager.default.fileExists(atPath: url.path) else { return Memory() }
    var d = try JSONDecoder().decode(Memory.self, from: Data(contentsOf: url))
    if d.knowledge == nil {
      d.knowledge = KnowledgeGraphStore()
      d.preferences.personalize = false
    }
    for i in d.tasks.indices where d.tasks[i].activeSeconds == nil {
      let total = d.recorded(d.tasks[i])
      if total > 0 { d.tasks[i].activeSeconds = total }
    }
    d.reconcile()
    return d
  }
  func save(_ memory: Memory) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try JSONEncoder().encode(memory).write(to: url, options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
  }
  func erase() throws {
    if FileManager.default.fileExists(atPath: url.path) {
      try FileManager.default.removeItem(at: url)
    }
  }
}
