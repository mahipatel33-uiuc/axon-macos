import Foundation

struct CommandPlan {
  var provider: any IntentProvider = CommandParser()
  func steps(_ request: String) -> [Intent] {
    let text = request.trim.replacingOccurrences(of: #"(?i)^hey\s+ax[oi]n\b[,!. ]*"#, with: "", options: .regularExpression)
    let requestText=text.trimmingCharacters(in:CharacterSet(charactersIn:".!?"))
    if AgentTool.parse(requestText.lowercased()) != nil{return [.context("agent "+requestText)]}
    let first = text.lowercased()
    if ["search web for ","search the web for ","search online for ","search wikipedia for "].contains(where:first.hasPrefix) {
      return [.unsupported]
    }
    if first.hasPrefix("add a task ") { return [.context("captureTask " + String(text.dropFirst(11)))] }
    if first.hasPrefix("ask model ") {
      let question = String(text.dropFirst(10))
      if let answer = QuickAnswer.answer(question) { return [.fact(answer)] }
      return [.askModel(question)]
    }
    // Dictated content, including conjunctions, must stay literal.
    if ["note ", "save a note ", "save this thought ", "add task ", "task ", "remember ", "remind me to ", "search ", "find ", "think ", "review ", "incubate ", "evaluate "].contains(where: first.hasPrefix) {
      return [single(text)]
    }
    let split = text.replacingOccurrences(of: #"(?i)(?:,\s*|\s+(?:and |then |and then ))(?:and )?(?:then )?(?=(?:open|start|restore|remind me where|focus|help me refocus|show my|pause|resume)\b)"#, with: "\u{1f}", options: .regularExpression)
    let items = split.components(separatedBy: "\u{1f}").map(single)
    guard items.count > 1 else { return items }
    guard items.count <= 6, items.allSatisfy({ intent in
      switch intent {
      case .open, .restore, .context("recap"), .focus(.some), .workspace: return true
      default: return false
      }
    }) else { return [.clarify("Please run these actions separately. Nothing started.")] }
    return items
  }

  func single(_ raw: String) -> Intent {
    let text = raw.trim.trimmingCharacters(in: CharacterSet(charactersIn: ".?!"))
    let key = text.lowercased().replacingOccurrences(of: "’", with: "'")
    if let answer = QuickAnswer.answer(text) { return .fact(answer) }
    switch key {
    case "add a task", "create a task": return .task("")
    case "start focusing on my next task", "focus on my next task", "start my next task": return .context("nextTask")
    case "move this task to tomorrow", "move my task to tomorrow": return .context("moveTask")
    case "break this task into smaller steps", "break this task down": return .context("taskSteps")
    case "hello", "hello axon", "hi", "are you there", "can you hear me": return .context("hello")
    case "what time is it", "tell me the time": return .context("clock")
    case "how much time is left", "how much time do i have left", "how much time is remaining": return .context("timer")
    case "restore my previous workspace", "restore my previous project", "open my most recent project", "open my selected applications": return .restore
    case "prepare my workspace", "open the resources i usually use", "what applications do i need for this task": return .context("workspace")
    case "start coding mode": return .workspace("coding")
    case "prepare my study environment", "open everything i need to study": return .workspace("study")
    case "get everything ready for research": return .workspace("research")
    case "remind me where i left off", "where did i leave off", "what should i work on next", "what's next", "what next": return .context("recap")
    case "i lost my train of thought", "recover my unfinished work": return .context("recover")
    case "i don't know where to start": return .simple
    case "how much time should i allow", "how long will that take": return .context("estimate")
    case "what is slowing me down", "why do i keep postponing this", "where do i usually get stuck", "what working strategy helps me most", "help me make this task easier", "why am i struggling to get started": return .context("friction")
    case "what do i need to do today", "plan my day", "help me prioritize my responsibilities", "create a study schedule": return .context("plan")
    case "prepare me for my next meeting": return .context("meeting")
    case "prepare me for tomorrow", "what about tomorrow": return .context("tomorrow")
    case "what tasks haven't i completed": return .tasks
    case "what was i doing last friday", "restore my previous research session", "show me my progress from last week", "find the document i was working on", "summarize my progress today": return .context(key)
    case "show my connected concepts", "what unexplored connections exist in my notes", "map everything related to this project": return .map("map")
    case "what interests have i been developing recently": return .map("topics")
    case "what ideas have i forgotten about", "recover an old idea that could help me now": return .map("unfinished")
    case "remember this idea", "save this thought": return .map("remember ")
    case "turn on do not disturb": return .clarify("Focus control isn’t connected. Choose Focus in Control Center.")
    case "organize my downloads": return .clarify("File moves aren’t supported. No files changed.")
    case "find my research documents", "search my authorized project resources": return .map("inspect")
    case "show me how this idea has evolved": return .map("inspect")
    default: break
    }
    if key.hasPrefix("create a space for ") { return .map("create-space " + text.dropFirst(19)) }
    if key.hasPrefix("show my "), key.hasSuffix(" space") { return .map("space " + text.dropFirst(8).dropLast(6)) }
    if key.hasPrefix("open my "), key.hasSuffix(" workspace") { return .workspace(String(text.dropFirst(8).dropLast(10)).trim) }
    if key.hasPrefix("save this thought ") { return .map("remember " + text.dropFirst(18)) }
    if key.hasPrefix("find everything i have about ") { return .map("find " + text.dropFirst(29)) }
    if ["what am i overlooking", "combine two ", "what assumptions ", "what information am i missing", "find contradictions ", "turn this idea ", "find a practical ", "what is the strongest ", "design an experiment ", "how could i make ", "identify problems ", "explore alternative ", "what questions ", "prepare an idea", "summarize my selected ", "find something i haven't", "find research relevant"].contains(where: key.hasPrefix) { return .review(text) }
    return provider.parse(raw.trim == text ? text : (["note ", "save a note ", "remember ", "task ", "add task ", "remind me to "].contains(where:key.hasPrefix) ? raw.trim : text))
  }
}

enum ActionRegistry {
  enum Risk { case view, localChange, application, workspace }
  struct Rule {
    let id:String
    let risk:Risk
    var requiresResourceCheck:Bool { risk == .application || risk == .workspace }
  }
  static func rule(_ action:Intent) -> Rule {
    let id = String(describing:action).prefix { $0 != "(" }
    let risk:Risk
    switch action {
    case .open: risk = .application
    case .workspace, .restore: risk = .workspace
    case .context("nextTask"),.context("moveTask"),.note,.task,.duration,.pause,.resume,.focus,.stop,.complete,.save,.remind,.context("postpone"),.context("snapshot"),.context("recover"): risk = .localChange
    default: risk = .view
    }
    return Rule(id:String(id),risk:risk)
  }
}
