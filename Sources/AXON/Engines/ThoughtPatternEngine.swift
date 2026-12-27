import Foundation
import NaturalLanguage

enum SemanticSearchService {
  static let stop = Set(
    "the and but you your for this from what how why where when are with into about can could would will that these have does should not our was here which their them then has using use than also"
      .split(separator: " ").map(String.init))
  static func words(_ text: String) -> [String] {
    text.folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")
    ).split { !$0.isLetter && !$0.isNumber }.map(String.init).filter {
      $0.count > 2 && !stop.contains($0)
    }
  }
  static func vector(_ text: String) -> [Double]? {
    NLEmbedding.sentenceEmbedding(for: .english)?.vector(for: String(text.prefix(500)))
  }
  static func cosine(_ a: [Double], _ b: [Double]) -> Double {
    let dot = zip(a, b).reduce(0.0) { $0 + $1.0 * $1.1 }
    let norm = sqrt(a.reduce(0) { $0 + $1 * $1 } * b.reduce(0) { $0 + $1 * $1 })
    return norm > 0 ? max(0, min(1, dot / norm)) : 0
  }
}
struct ThoughtPatternEngine {
  let records: [UUID: Node]
  var postings = [String: Set<UUID>]()
  var sessions = [UUID: Set<UUID>]()
  let graph: KnowledgeGraphStore
  init(_ graph: KnowledgeGraphStore, project: UUID?, all: Bool = false, only: Set<UUID>? = nil) {
    self.graph = graph
    records = Dictionary(
      uniqueKeysWithValues: graph.visible(project, all: all).filter {
        only?.contains($0.id) ?? true
      }.map { ($0.id, $0) })
    for n in records.values { for t in n.terms.keys { postings[t, default: []].insert(n.id) } }
    for e in graph.events where e.event == "view" && records[e.subject] != nil {
      if let id = e.session { sessions[e.subject, default: []].insert(id) }
    }
  }
  func themes() -> [(String, Int)] {
    postings.compactMap { key, ids in ids.count >= 2 ? (key, ids.count) : nil }.sorted {
      $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1
    }
  }
  func similarity(_ a: Node, _ b: Node) -> Double {
    let terms = Set(a.terms.keys).union(b.terms.keys)
    func weights(_ n: Node) -> [Double] {
      terms.map { t in
        let idf = log(Double(records.count + 1) / Double((postings[t]?.count ?? 0) + 1)) + 1
        return Double(n.terms[t] ?? 0) * idf
      }
    }
    let lexical = SemanticSearchService.cosine(weights(a), weights(b))
    if graph.semantic, let x = a.embedding, let y = b.embedding {
      return (lexical + SemanticSearchService.cosine(x, y)) / 2
    }
    return lexical
  }
  func suggestion(_ from: UUID, _ to: UUID, now: Date = Date()) -> Edge? {
    let pair = Edge.key(from, to)
    guard from != to, let a = records[from], let b = records[to], graph.compatible(a, b),
      !graph.rejected.contains(pair), !graph.hidden.contains(pair)
    else { return nil }
    let x = Set(a.terms.keys)
    let y = Set(b.terms.keys)
    let shared = x.intersection(y)
    let tags = Set(a.tags.map { $0.lowercased() }).intersection(b.tags.map { $0.lowercased() })
      .subtracting([""])
    let together = (sessions[from] ?? []).intersection(sessions[to] ?? []).count
    let projectLink =
      (a.kind == .project && b.project == a.id) || (b.kind == .project && a.project == b.id)
    guard shared.count >= 2 || !tags.isEmpty || together >= 2 || projectLink else { return nil }
    let jaccard = Double(shared.count) / Double(max(1, x.union(y).count))
    let age = max(0, now.timeIntervalSince(min(a.touched, b.touched)))
    let confirmed = graph.edges.first { $0.pair == pair }?.confirmed
    let score = graph.weights.score([
      similarity(a, b), tags.isEmpty ? jaccard : 1, together > 0 ? Double(together) / 3 : nil,
      exp2(-age / (86400 * max(1, graph.halfLife))), confirmed == true ? 1 : nil,
    ])
    var reasons = [String]()
    if projectLink { reasons.append("Assigned to this project") }
    if !shared.isEmpty {
      reasons.append("Shared terms · " + shared.sorted().prefix(6).joined(separator: ", "))
    }
    if !tags.isEmpty { reasons.append("Tags · " + tags.sorted().joined(separator: ", ")) }
    if together > 0 { reasons.append("Viewed together in \(together) focus sessions") }
    return Edge(
      from: from, to: to,
      type: projectLink
        ? .part
        : together >= 2
          ? .together
          : a.kind == .solution
            ? .applies
            : a.kind == .project && b.kind == .project
              ? .depends : a.project != b.project ? .combine : .concept,
      evidence: reasons.joined(separator: " · "), strength: score, generated: true)
  }
  func neighbors(_ id: UUID) -> [Edge] {
    guard let n = records[id] else { return [] }
    var ids = Set<UUID>()
    for word in n.terms.keys { ids.formUnion(postings[word] ?? []) }
    for item in records.values
    where item.project == id || item.id == n.project || sessions[item.id] != nil
      || !item.tags.isEmpty
    { ids.insert(item.id) }
    let saved = graph.edges.filter { e in e.other(id).map { records[$0] != nil } ?? false }.map {
      link -> Edge in
      var result = link
      if link.generated, let updated = suggestion(link.from, link.to) {
        result.strength = updated.strength
      }
      return result
    }.sorted { $0.strength > $1.strength }
    ids.subtract(saved.compactMap { $0.other(id) })
    return saved + ids.compactMap { suggestion(id, $0) }.sorted { $0.strength > $1.strength }
  }
  func path(_ a: UUID, _ b: UUID) -> [UUID] {
    guard records[a] != nil, records[b] != nil else { return [] }
    var queue = [[a]]
    var seen: Set<UUID> = [a]
    var i = 0
    while i < queue.count {
      let path = queue[i]
      i += 1
      guard let end = path.last else { continue }
      if end == b { return path }
      for edge in graph.edges where edge.confirmed {
        if let next = edge.other(end), records[next] != nil, seen.insert(next).inserted {
          queue.append(path + [next])
        }
      }
    }
    return []
  }
}
struct LivingMemoryEngine {
  let engine: ThoughtPatternEngine
  func frequencyDate(_ n: Node, _ count: Int) -> Date {
    count > 0 ? max(n.visited ?? n.touched, n.touched) : n.touched
  }
  func search(_ query: String, context: UUID?, now: Date = Date()) -> [(Node, String)] {
    let tokens = Set(SemanticSearchService.words(query))
    let graph = engine.graph
    var visits = [UUID: Int]()
    var votes = [UUID: Double]()
    var weights = [UUID: Double]()
    for e in graph.events {
      if e.event == "view" { visits[e.subject, default: 0] += 1 }
      if e.event == "relevance" { votes[e.subject, default: 0] += e.value }
    }
    for e in graph.edges where engine.records[e.from] != nil && engine.records[e.to] != nil {
      for id in [e.from, e.to] { weights[id] = max(weights[id] ?? 0, e.strength) }
    }
    var ranked = [(Node, Double, String)]()
    for n in engine.records.values {
      let matches = tokens.intersection(n.terms.keys)
      let literal = n.content.localizedCaseInsensitiveContains(query)
      guard query.isEmpty || literal || !matches.isEmpty else { continue }
      let last = frequencyDate(n, visits[n.id] ?? 0)
      let age = max(0, now.timeIntervalSince(last))
      let decay = exp2(-age / (86400 * max(1, graph.halfLife)))
      let frequency = visits[n.id] ?? 0
      var score = Double(matches.count) * 4 + decay + Double(n.importance) * 0.2
      score +=
        min(1, Double(frequency) / 5) + (weights[n.id] ?? 0) + max(-2, min(2, votes[n.id] ?? 0))
      if n.project == context { score += 1 }
      if literal { score += 2 }
      if n.pinned { score += 3 }
      let why = [
        n.source, matches.sorted().joined(separator: ", "), n.pinned ? "Pinned" : "",
        n.project == context ? "Current scope" : "", "Importance \(n.importance)/5",
        frequency > 0 ? "\(frequency) visits" : "", last.formatted(),
      ].filter { !$0.isEmpty }.joined(separator: " · ")
      ranked.append((n, score, why))
    }
    return ranked.sorted { $0.1 == $1.1 ? $0.0.title < $1.0.title : $0.1 > $1.1 }.map {
      ($0.0, $0.2)
    }
  }
}
extension ThoughtPatternEngine {
  func initialLinks(_ nodes: [Node]) -> [Edge] {
    let shown = Set(nodes.map(\.id))
    var result = graph.edges.filter { shown.contains($0.from) && shown.contains($0.to) }
    var pairs = Set(result.map(\.pair))
    for (i, a) in nodes.prefix(9).enumerated() {
      for b in nodes.prefix(9).dropFirst(i + 1) where !pairs.contains(Edge.key(a.id, b.id)) {
        if let link = suggestion(a.id, b.id) {
          result.append(link)
          pairs.insert(link.pair)
        }
      }
    }
    return result
  }
  func emerging(now: Date = Date()) -> [String] {
    let week = now.addingTimeInterval(-604800)
    let previous = week.addingTimeInterval(-604800)
    return postings.compactMap { word, ids -> String? in
      let dates = ids.compactMap { records[$0]?.created }
      let recent = dates.filter { $0 >= week && $0 <= now }.count
      let older = dates.filter { $0 >= previous && $0 < week }.count
      guard recent >= 3, recent > older * 2 else { return nil }
      return "\(word) · \(recent) new entries this week, \(older) the preceding week"
    }.sorted()
  }
}
