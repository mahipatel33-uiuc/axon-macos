import CoreGraphics
import Foundation

enum Kind: String, Codable, CaseIterable {
  case idea, project, topic, goal, note, question, concept, skill, document, task, interest,
    decision, problem, solution, resource, session, reminder, routine
}
enum Scope: String, Codable, CaseIterable {
  case manual, notes, tasks, projects, intentions, routines, sessions, files, folders, links,
    calendar, reminders
  var mirrored: Bool {
    [.notes, .tasks, .projects, .intentions, .routines, .sessions].contains(self)
  }
}
enum Relation: String, Codable, CaseIterable {
  case related = "Related to"
  case inspired = "Inspired by"
  case depends = "Depends on"
  case supports = "Supports"
  case contradicts = "Contradicts"
  case part = "Part of"
  case applies = "Applies to"
  case solves = "Solves"
  case raises = "Raises a question about"
  case together = "Frequently accessed together"
  case concept = "Shares a concept"
  case combine = "Could be combined with"
}
struct Revision: Identifiable, Codable {
  var id = UUID()
  var date = Date()
  var title: String
  var text: String
  var reason: String
}
struct Node: Identifiable, Codable {
  var id = UUID()
  var title: String
  var text = ""
  var kind: Kind = .idea
  var created = Date()
  var touched = Date()
  var scheduled: Date?
  var scheduledEnd: Date?
  var visited: Date?
  var source = "Entered in AXON"
  var scope: Scope = .manual
  var tags = [String]()
  var project: UUID?
  var importance = 2
  var excluded = false
  var pinned = false
  var confirmed = true
  var embedding: [Double]?
  var revisions = [Revision]()
  var terms = [String: Int]()
  var resolved = false
  var label: String { String(title.prefix(65)) }
  var content: String { ([title, text] + tags).joined(separator: " ") }
  mutating func index() {
    terms = [:]
    embedding = nil
    for word in SemanticSearchService.words(content) { terms[word, default: 0] += 1 }
  }
}
struct Edge: Identifiable, Codable {
  var id = UUID()
  var from: UUID
  var to: UUID
  var type: Relation
  var evidence: String
  var strength: Double
  var created = Date()
  var reinforced = Date()
  var generated = false
  var confirmed = false
  var pair: String { Self.key(from, to) }
  static func key(_ a: UUID, _ b: UUID) -> String {
    [a.uuidString, b.uuidString].sorted().joined(separator: "/")
  }
  func other(_ id: UUID) -> UUID? { id == from ? to : id == to ? from : nil }
}
struct Weights: Codable {
  var similarity = 0.35, concept = 0.25, together = 0.20, recency = 0.10, confirmation = 0.10
  func score(_ values: [Double?]) -> Double {
    var sum = 0.0
    var total = 0.0
    for (weight, value) in zip([similarity, concept, together, recency, confirmation], values) {
      if let value, weight > 0 {
        sum += weight * min(1, max(0, value))
        total += weight
      }
    }
    return total == 0 ? 0 : sum / total
  }
}
struct Space: Identifiable, Codable {
  var id = UUID()
  var name: String
  var positions = [UUID: CGPoint]()
  var groups = [UUID: String]()
  var bookmark: CGPoint?
  var zoom = 1.0
}
struct Moment: Identifiable, Codable {
  var id = UUID()
  var date = Date()
  var task: UUID
  var project: UUID?
  var title: String
  var last: String
  var next: String
  var notes = [UUID]()
  var resources = [ApplicationReference]()
  var remaining: Int?
  var bookmark = false
}
struct Observation: Identifiable, Codable {
  var id = UUID()
  var date = Date()
  var subject: UUID
  var event: String
  var value = 1.0
  var session: UUID?
}
enum JobState: String, Codable { case queued, running, complete, cancelled, expired, unavailable }
struct Assignment: Identifiable, Codable {
  var id = UUID()
  var objective: String
  var sources: [UUID]
  var tools: Set<String>
  var perspectives: Set<String>
  var deadline: Date
  var budget: Int
  var provider = "Local rules"
  var state: JobState = .queued
  var brief = ""
  var finished: Date?
  var announced = false
}
struct KnowledgeGraphStore: Codable {
  var nodes = [UUID: Node]()
  var edges = [Edge]()
  var rejected = Set<String>()
  var hidden = Set<String>()
  var refreshCalendar: Bool?
  var scopes: Set<Scope> = [.manual]
  var privateProjects = Set<UUID>()
  var ignored = Set<UUID>()
  var cross = false, semantic = false, suggestions = true, morning = false, recordTimeline = false,
    clockPreference = false
  var halfLife = 45.0
  var weights = Weights()
  var spaces = [Space]()
  var moments = [Moment]()
  var events = [Observation]()
  var jobs = [Assignment]()
  var muted = Set<UUID>()
  var avoided = Set<String>()
  var accepted = [String: Int]()
  func allows(_ p: UUID?) -> Bool { p.map { !privateProjects.contains($0) } ?? true }
  func permits(_ n: Node) -> Bool {
    scopes.contains(n.scope) && !n.excluded && allows(n.project) && !ignored.contains(n.id)
  }
  func compatible(_ a: Node, _ b: Node) -> Bool {
    permits(a) && permits(b) && (cross || a.project == b.project)
  }
  func visible(_ project: UUID?, all: Bool = false) -> [Node] {
    nodes.values.filter { permits($0) && ((cross && all) || $0.project == project) }
  }
  func authorized(_ ids: [UUID]) -> Bool {
    guard let first = ids.first.flatMap({ nodes[$0] }) else { return false }
    return ids.allSatisfy { id in nodes[id].map { compatible(first, $0) } ?? false }
  }
  func duplicate(_ node: Node) -> Node? {
    nodes.values.first {
      $0.id != node.id && $0.project == node.project && permits($0)
        && $0.title.trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare(
          node.title.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
    }
  }
  mutating func invalidate(_ ids: Set<UUID>) {
    guard !ids.isEmpty else { return }
    edges.removeAll { ids.contains($0.from) || ids.contains($0.to) }
    jobs.removeAll { !ids.isDisjoint(with: $0.sources) }
    events.removeAll { ids.contains($0.subject) }
    muted.subtract(ids)
    let keys = Set(ids.map(\.uuidString))
    hidden = hidden.filter { keys.isDisjoint(with: $0.components(separatedBy: "/")) }
    rejected = rejected.filter { keys.isDisjoint(with: $0.components(separatedBy: "/")) }
    for i in spaces.indices {
      spaces[i].positions = spaces[i].positions.filter { !ids.contains($0.key) }
      spaces[i].groups = spaces[i].groups.filter { !ids.contains($0.key) }
    }
  }
  mutating func remove(_ ids: Set<UUID>) {
    invalidate(ids)
    for id in ids { nodes[id] = nil }
  }
  mutating func put(_ input: Node, reason: String = "Revision") {
    var n = input
    if let prior = nodes[n.id] {
      if prior.content == n.content && prior.project == n.project && prior.kind == n.kind
        && prior.excluded == n.excluded && prior.resolved == n.resolved
      {
        n.terms = prior.terms
        n.embedding = prior.embedding
        nodes[n.id] = n
        return
      }
      if prior.scope == .manual {
        n.revisions.append(Revision(title: prior.title, text: prior.text, reason: reason))
      }
      if prior.project != n.project || n.excluded {
        invalidate([n.id])
      } else {
        edges.removeAll { $0.other(n.id) != nil && $0.generated && !$0.confirmed }
        jobs.removeAll { $0.sources.contains(n.id) }
      }
    }
    n.touched = Date()
    n.index()
    nodes[n.id] = n
  }
  mutating func link(_ e: Edge) {
    guard e.from != e.to, authorized([e.from, e.to]) else { return }
    edges.removeAll { $0.pair == e.pair }
    edges.append(e)
    rejected.remove(e.pair)
    hidden.remove(e.pair)
  }
  mutating func reject(_ e: Edge, forever: Bool) {
    edges.removeAll { $0.pair == e.pair }
    jobs.removeAll { $0.sources.contains(e.from) && $0.sources.contains(e.to) }
    if forever { hidden.insert(e.pair) } else { rejected.insert(e.pair) }
  }
  mutating func merge(_ a: UUID, _ b: UUID) {
    guard a != b, var first = nodes[a], let second = nodes[b], first.scope == .manual,
      second.scope == .manual, first.project == second.project, authorized([a, b])
    else { return }
    first.text += "\n" + second.title + "\n" + second.text
    first.tags = Array(Set(first.tags + second.tags)).sorted()
    first.revisions += second.revisions
    let links = edges.filter { $0.other(b) != nil && $0.confirmed }
    remove([b])
    put(first, reason: "Merged")
    for var e in links {
      if e.from == b { e.from = a } else { e.to = a }
      if !edges.contains(where: { $0.pair == e.pair }) { link(e) }
    }
  }
}
