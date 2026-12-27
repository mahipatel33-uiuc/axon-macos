import Foundation

enum Intent: Equatable {
  case task(String)
  case note(String)
  case remind(String)
  case open(String)
  case workspace(String)
  case search(String)
  case focus(Int?)
  case duration(Int)
  case pause, resume, stop, complete, save, simple, tasks, today, notes, restore, normal, help
  case clarify(String)
  case review(String)
  case askModel(String)
  case fact(String)
  case context(String)
  case map(String)
  case journal
  case unsupported
}
protocol IntentProvider { func parse(_ raw: String) -> Intent }
struct CommandParser: IntentProvider {
  func parse(_ raw: String) -> Intent {
    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let key = text.lowercased().replacingOccurrences(of: "’", with: "'")
    switch key {
    case "": return .clarify("What would you like to do?")
    case "journal", "open journal", "open my journal", "axon journal", "open axon journal":
      return .journal
    case "open": return .clarify("Which application should I open?")
    case "start", "continue": return .clarify("Start focus or a workspace?")
    case "focus", "start focus", "start a focus session": return .focus(nil)
    case "pause", "pause my current task": return .pause
    case "resume", "continue my last project", "resume work": return .resume
    case "stop", "stop focus": return .stop
    case "complete task", "finish task": return .complete
    case "save a note", "note", "quick note": return .note("")
    case "remember where i left off", "save progress": return .save
    case "restore workspace": return .restore
    case "help me get started", "i'm overwhelmed", "overwhelmed": return .simple
    case "normal": return .normal
    case "tasks", "show my tasks": return .tasks
    case "today", "show my tasks for today": return .today
    case "notes", "show notes": return .notes
    case "help": return .help
    case "remind me", "remind me to": return .remind("")
    case "add task", "task": return .task("")
    default: break
    }
    if let match = key.wholeMatch(
      of:
        #/start (?:a )?([0-9]+)[ -]minutes? focus session|focus ([0-9]+)|(?:change my focus duration to|set focus) ([0-9]+) minutes?/#
    ) {
      guard let n = Int(String(match.1 ?? match.2 ?? match.3 ?? "")), (1...240).contains(n) else {
        return .clarify("How many minutes, from 1 to 240?")
      }
      return match.3 == nil ? .focus(n) : .duration(n)
    }
    if key.hasPrefix("start "), key.hasSuffix(" workspace") {
      var name = String(text.dropFirst(6).dropLast(10))
      if name.lowercased().hasPrefix("my ") { name = String(name.dropFirst(3)) }
      return .workspace(name.trim)
    }
    for (prefix, make) in [
      ("open ", Intent.open), ("note ", Intent.note), ("save a note ", Intent.note),
      ("add task ", Intent.task), ("task ", Intent.task), ("remind me to ", Intent.remind),
      ("search ", Intent.search), ("run ", Intent.workspace),
    ] {
      if key.hasPrefix(prefix) { return make(String(text.dropFirst(prefix.count)).trim) }
    }
    let ask = key.trimmingCharacters(in: CharacterSet(charactersIn: ".?!"))
    switch ask {
    case "refocus", "i got distracted", "help me refocus", "what was i doing",
      "take me back to my last task", "help me get started again", "continue where i left off":
      return .context("recover")
    case "snapshot", "bookmark context": return .context("snapshot")
    case "predict workspace", "suggest workspace": return .context("workspace")
    case "postpone", "postpone task": return .context("postpone")
    case "timeline", "context time machine", "what was i working on yesterday",
      "what was i working on last week", "restore my research session from last friday",
      "show me my progress from two weeks ago", "take me back to my previous coding session",
      "what changed between these two sessions":
      return .context(ask)
    case "thought map", "show my thought map", "map", "connect my ideas",
      "how are these two ideas connected", "space", "spaces":
      return .map("map")
    case "show connections between my projects": return .map("projects")
    case "what topics do i keep returning to", "explore my research interests", "recurring topics",
      "patterns":
      return .map("topics")
    case "what did i decide about this project": return .map("decisions")
    case "find my unfinished ideas": return .map("unfinished")
    case "remember this", "remember": return .map("remember ")
    case "forget this information", "why did you remember this",
      "show me everything related to this topic":
      return .map("inspect")
    default: break
    }
    if ask.hasPrefix("find potential weaknesses") || ask.hasPrefix("find the strongest argument") {
      return .review(text)
    }
    for prefix in [
      "remember this ", "remember ", "what information do i have related to ",
      "show me everything related to ", "find ",
    ] where key.hasPrefix(prefix) {
      return .map(
        (prefix.hasPrefix("remember") ? "remember " : "find ")
          + String(text.dropFirst(prefix.count)).trimmingCharacters(
            in: CharacterSet(charactersIn: "?")))
    }
    if ["incubate", "review idea", "briefs", "incubation", "show my briefs"].contains(ask) {
      return .review(ask == "show my briefs" ? "briefs" : ask)
    }
    if [
      "think about ", "develop this idea", "explore connections between ", "identify unresolved ",
      "find potential weaknesses", "review this selected code", "evaluate this ", "challenge my ",
      "combine neuroscience ", "find the strongest argument ", "incubate ",
    ].contains(where: ask.hasPrefix) {
      return .review(text)
    }
    return .unsupported
  }
}
extension String { var trim: String { trimmingCharacters(in: .whitespacesAndNewlines) } }
