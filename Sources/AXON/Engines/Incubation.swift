import Foundation

enum Perspective: String, CaseIterable {
  case engineer = "Engineer"
  case psychologist = "Psychologist"
  case cognitive = "Cognitive science"
  case founder = "Entrepreneur"
  case designer = "Product designer"
  case scientist = "Scientific researcher"
  case critic = "Critical reviewer"
  case ethics = "Privacy and ethics"
  var prompt: String {
    switch self {
    case .engineer:
      return "What input, output and performance limit would make a single implementation testable?"
    case .psychologist:
      return "Where can a person pause, decline a suggestion or choose a smaller step?"
    case .cognitive:
      return "What must someone remember after an interruption, and can a cue replace that demand?"
    case .founder:
      return "What existing alternative would a user leave, and which switching cost matters?"
    case .designer:
      return "Can the core action be completed with a keyboard and no extra navigation?"
    case .scientist:
      return "Which comparison and observable outcome would disprove the expected benefit?"
    case .critic:
      return
        "If the main assumption fails, would a simpler manual approach achieve the same result?"
    case .ethics: return "Which data can be omitted, and what happens when someone revokes consent?"
    }
  }
  static func requested(_ text: String) -> Set<String> {
    let key = text.lowercased()
    if key.contains("every perspective") { return Set(allCases.map(\.rawValue)) }
    var roles = Set(allCases.filter { key.contains($0.rawValue.lowercased()) }.map(\.rawValue))
    if key.contains("neuroscience") { roles.insert(Self.cognitive.rawValue) }
    if key.contains("challenge") || key.contains("against") || key.contains("weakness") {
      roles.insert(Self.critic.rawValue)
    }
    return roles.isEmpty ? [Self.engineer.rawValue, Self.critic.rawValue] : roles
  }
}
enum PerspectiveReasoningEngine {
  static func review(_ roles: Set<String>, topic: String, gaps: [String], problem: String?)
    -> String
  {
    let selected = Perspective.allCases.filter { roles.contains($0.rawValue) }
    let lenses = selected.map { $0.rawValue + " · " + $0.prompt }.joined(separator: "\n")
    let trade =
      roles.contains(Perspective.ethics.rawValue) && roles.contains(Perspective.founder.rawValue)
      ? "Compare broader adoption measurement with collecting less personal data."
      : roles.contains(Perspective.engineer.rawValue)
        && roles.contains(Perspective.psychologist.rawValue)
        ? "Compare fewer steps through automation with preserving the user’s ability to decline."
        : "No disagreement established. Compare the proposed workflow with a manual alternative."
    let focus = problem ?? topic
    return """
      Review prompts for “\(topic)” · local rules
      \(lenses)

      Recommendation · Test a single step addressing “\(focus)” before expanding the scope.
      Reason · \(gaps.first ?? "The selected records alone cannot verify the outcome.")
      Feasibility · Unverified. Specify one dependency and test its failure case.
      Human benefit to test · Can someone complete the step with less effort?
      Trade-off · \(trade)
      Risk · A successful demonstration could conceal a problem in a less common case.
      Evidence needed · Compare time, errors and reported effort against the current method.
      Smallest experiment · Try one representative task both ways and record the first point of failure.
      Next · Write a pass criterion for “\(focus)” before the trial.
      """
  }
}
protocol ModelProvider: Sendable {
  var name: String { get }
  func analyze(_ job: Assignment, graph: KnowledgeGraphStore) async throws -> String
}
enum AnalysisError: Error { case expired, unavailable, revoked }
struct LocalRules: ModelProvider {
  let name = "Local rules"
  static let options = [
    "Connections", "Questions", "Gaps and conflicts", "Code checks", "Perspectives",
  ]
  static func check(_ job: Assignment) throws {
    try Task.checkCancellation()
    guard Date() < job.deadline else { throw AnalysisError.expired }
  }
  func analyze(_ job: Assignment, graph: KnowledgeGraphStore) async throws -> String {
    try Self.check(job)
    guard job.provider == name else { throw AnalysisError.unavailable }
    guard graph.authorized(job.sources), job.sources.count <= 12, job.budget > 0,
      !job.tools.isEmpty, job.tools.isSubset(of: Set(Self.options))
    else { throw AnalysisError.revoked }
    var g = KnowledgeGraphStore()
    g.cross = graph.cross
    g.scopes = graph.scopes
    g.weights = graph.weights
    g.hidden = graph.hidden
    g.rejected = graph.rejected
    var docs = [Node]()
    var findings = [String]()
    var connections = [String]()
    var questions = [String: Int]()
    var gaps = [String]()
    let amount = min(48000, job.budget) / job.sources.count
    var truncated = false
    for id in job.sources {
      try Self.check(job)
      guard var n = graph.nodes[id] else { throw AnalysisError.revoked }
      let content = n.content
      if content.count > amount { truncated = true }
      n.title = String(n.title.prefix(amount))
      n.text = String(n.text.prefix(max(0, amount - n.title.count)))
      let available = max(0, amount - n.title.count - n.text.count)
      n.tags = n.tags.filter { !$0.isEmpty }
      if n.tags.joined(separator: " ").count > available { n.tags = [] }
      n.revisions = []
      n.index()
      g.nodes[id] = n
      docs.append(n)
      if job.tools.contains("Questions") && !n.resolved {
        if n.kind == .question { questions[n.title.lowercased(), default: 0] += 1 }
        for sentence in n.text.split(whereSeparator: { $0 == "\n" || $0 == "." || $0 == "!" }).map({
          String($0).trim
        }) where sentence.hasSuffix("?") {
          questions[String(sentence.lowercased().prefix(180)), default: 0] += 1
        }
      }
      if job.tools.contains("Code checks") && n.kind == .document {
        for (i, line) in n.text.split(separator: "\n", omittingEmptySubsequences: false)
          .enumerated() where findings.count < 8
        {
          if line.contains("try!") || line.contains("as!") || line.contains("fatalError(")
            || line.contains("except:") || line.contains("catch {}")
          {
            findings.append(
              "\(n.label) line \(i+1) · Check error handling around “\(line.prefix(85))”. This is a text match."
            )
          }
        }
      }
    }
    let engine = ThoughtPatternEngine(g, project: docs.first?.project, all: true)
    let topics = job.tools.contains("Connections") ? engine.themes() : []
    if job.tools.contains("Connections") {
      if !topics.isEmpty {
        findings.append(
          "Repeated terms · "
            + topics.prefix(5).map { "\($0.0) (\($0.1) items)" }.joined(separator: ", "))
      }
    }
    for (i, a) in docs.enumerated() {
      for b in docs.dropFirst(i + 1) {
        try Self.check(job)
        guard !g.hidden.contains(Edge.key(a.id, b.id)), !g.rejected.contains(Edge.key(a.id, b.id))
        else { continue }
        if job.tools.contains("Connections"), let e = engine.suggestion(a.id, b.id),
          connections.count < 5
        {
          connections.append(
            "\(a.label) ↔ \(b.label) · \(e.evidence). Compare whether one reusable step could serve both."
          )
        }
        if job.tools.contains("Gaps and conflicts") {
          let negations = [" not ", " never ", " disable ", " prohibit ", " no "]
          func negative(_ n: Node) -> Bool {
            let text = " " + n.content.lowercased() + " "
            return negations.contains(where: text.contains)
          }
          if negative(a) != negative(b), Set(a.terms.keys).intersection(b.terms.keys).count >= 2,
            findings.count < 10
          {
            findings.append(
              "Possible conflict · [\(i+1)] \(a.label) and [\((docs.firstIndex{$0.id==b.id} ?? 0)+1)] \(b.label) differ in negative wording. Is that intentional?"
            )
          }
        }
      }
    }
    if job.tools.contains("Gaps and conflicts") {
      let body = docs.map { $0.content.lowercased() }.joined(separator: " ")
      for (label, words) in [
        ("Knowledge", ["definition", "explain", "because"]),
        ("Evidence", ["test", "observed", "data", "experiment"]),
        ("Resources", ["resource", "document", "tool", "budget"]),
        ("Implementation", ["implement", "prototype", "code"]),
        ("Decision", ["decide", "decision", "chose"]),
      ] {
        if !words.contains(where: body.contains) {
          gaps.append(label + " · No marker found in this excerpt. Verify what is missing.")
        }
      }
      if let problem = docs.first(where: { $0.kind == .problem && !$0.resolved }) {
        findings.append("Unresolved problem · " + problem.label)
      }
    }
    try Self.check(job)
    let requested = Set(SemanticSearchService.words(job.objective))
    let firstMatch = docs.max { a, b in
      requested.intersection(a.terms.keys).count < requested.intersection(b.terms.keys).count
    }
    let topic =
      topics.first(where: { requested.contains($0.0) })?.0 ?? firstMatch?.label ?? job.objective
    let unanswered = questions.sorted { $0.value > $1.value }.prefix(5).map {
      "\($0.key) (\($0.value) mentions)"
    }
    func lines(_ rows: [String]) -> String {
      rows.isEmpty ? "No result from the enabled checks." : rows.joined(separator: "\n")
    }
    let review =
      job.tools.contains("Perspectives")
      ? PerspectiveReasoningEngine.review(
        job.perspectives, topic: topic, gaps: gaps,
        problem: docs.first { $0.kind == .problem && !$0.resolved }?.label) : ""
    let sources = docs.enumerated().map {
      "[\($0.offset+1)] \($0.element.label) · \($0.element.source)"
    }
    return """
      Objective · \(job.objective)
      Examined · \(docs.count) selected items within a \(job.budget)-character limit. \(job.tools.sorted().joined(separator:", "))

      Findings
      \(lines(findings))

      Possible connections
      \(lines(connections))

      Improvements and evidence gaps
      \(lines(gaps))
      \(review)

      Questions to check for answers
      \(lines(unanswered))

      Limitations · Local text rules only. \(truncated ? "Some material was truncated.":"") No web research, code execution, expert assessment or validation of claims.
      Next action · \(unanswered.first.map{"Look for evidence answering “"+$0+"”"} ?? "Compare a manual first step for “"+topic+"” with one alternative.")

      Sources
      \(lines(sources))
      """
  }
}
enum IncubationJobManager {
  static func eligible(_ job: Assignment, in g: KnowledgeGraphStore, now: Date = Date()) -> Bool {
    [.running, .queued].contains(job.state) && job.deadline > now && g.authorized(job.sources)
  }
  static func cancel(_ id: UUID, in g: inout KnowledgeGraphStore) {
    if let i = g.jobs.firstIndex(where: { $0.id == id && [.running, .queued].contains($0.state) }) {
      g.jobs[i].state = .cancelled
    }
  }
}
@MainActor extension Companion {
  func shortReview(_ id: UUID) {
    guard panel == .incubate, worker == nil, ProcessInfo.processInfo.thermalState.rawValue < 2
    else { return }
    runQueue(short: id)
  }
  func runQueue(
    short: UUID? = nil,
    powerAvailable: Bool = !ProcessInfo.processInfo.isLowPowerModeEnabled
      && ProcessInfo.processInfo.thermalState.rawValue < 2
  ) {
    guard !locked else { return }
    if data.graph.jobs.contains(where: { $0.state == .queued || $0.state == .running })
      && worker == nil
    {
      checkSources()
    }
    let g = data.graph
    if let id = workerID, !g.jobs.contains(where: { $0.id == id && $0.state == .running }) {
      worker?.cancel()
      worker = nil
      workerID = nil
    }
    if g.morning && g.suggestions && suggestion == nil && !isRunning && panel == nil
      && feedback.isEmpty && (6...11).contains(Calendar.current.component(.hour, from: Date())),
      let i = g.jobs.firstIndex(where: {
        $0.state == .complete && !$0.announced && !$0.brief.isEmpty
      })
    {
      data.graph.jobs[i].announced = true
      tell(
        "Your local review of \(g.jobs[i].sources.count) items is ready. Type briefs to read it.")
    }
    guard worker == nil,
      let i = g.jobs.firstIndex(where: {
        [.queued, .running].contains($0.state) && (short == nil || short == $0.id)
      })
    else { return }
    var job = g.jobs[i]
    guard IncubationJobManager.eligible(job, in: g) else {
      data.graph.jobs[i].state = .expired
      return
    }
    if short != nil {
      guard panel == .incubate, ProcessInfo.processInfo.thermalState.rawValue < 2 else { return }
      job.budget = min(4000, job.budget)
    } else if !powerAvailable {
      return
    }
    data.graph.jobs[i].state = .running
    workerID = job.id
    let assignment = job
    let task = Task.detached(priority: .utility) {
      try await LocalRules().analyze(assignment, graph: g)
    }
    worker = task
    Task { @MainActor in
      let result = await task.result
      guard workerID == job.id else { return }
      worker = nil
      workerID = nil
      checkSources()
      guard
        let index = data.graph.jobs.firstIndex(where: { $0.id == job.id && $0.state == .running })
      else { return }
      var updated = job
      if !IncubationJobManager.eligible(job, in: data.graph) {
        updated.state = .expired
      } else {
        switch result {
        case .success(let brief):
          updated.brief = brief
          updated.state = .complete
          updated.finished = Date()
        case .failure(let err): updated.state = err is CancellationError ? .cancelled : .unavailable
        }
      }
      data.graph.jobs[index] = updated
    }
  }
}
