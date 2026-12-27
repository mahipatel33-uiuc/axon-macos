import Foundation

struct Conversation {
  private var expires = Date.distantPast
  private var previous:Intent?
  private var subject:UUID?
  mutating func resolve(_ text:String,task:UUID?,now:Date = Date()) -> [Intent] {
    let key = text.trim.lowercased().trimmingCharacters(in:CharacterSet(charactersIn:"!.?"))
    let active = now < expires && subject == task
    if ["cancel","never mind","nevermind"].contains(key) {
      self = Conversation()
      return [.clarify("Cancelled.")]
    }
    var plan = CommandPlan().steps(text)
    if ["open it","the previous one","that project","remember that","do the same thing tomorrow"].contains(key) {
      guard active, let previous else { return [.clarify("Which item do you mean?")] }
      switch (key,previous) {
      case ("open it",.open),("the previous one",.open): plan = [previous]
      case ("that project",.context("recap")) where task != nil: plan = [.map("map")]
      case ("remember that",.context("recap")) where task != nil: plan = [.save]
      case ("do the same thing tomorrow",.context("plan")): plan = [.context("tomorrow")]
      default: return [.clarify("Please name the item and action.")]
      }
    } else if active && key.hasSuffix(" too") {
      let action = CommandPlan().steps(String(key.dropLast(4)))
      if case .focus = action.first { plan = action }
    }
    // Retain only bounded references, never a raw transcript or dictated note.
    previous = nil
    if plan.count == 1 {
      switch plan[0] {
      case .open(let app) where !app.contains("/") && app.count < 80: previous = .open(app)
      case .context("recap"), .context("plan"): previous = plan[0]
      default: break
      }
    }
    subject = task
    expires = now.addingTimeInterval(45)
    return plan
  }
  mutating func purge(_ now:Date) { if now >= expires { previous = nil } }
}

// Ephemeral voice turns are deliberately separate from command history and saved memory.
struct VoiceConversation {
  static let window = 12
  private var turns = [String]()
  var context: String? { turns.isEmpty ? nil : turns.joined(separator:"\n") }
  mutating func append(_ question:String,_ answer:String) {
    turns.append("User: \(question.prefix(300))\nAXON: \(answer.prefix(500))")
    turns = Array(turns.suffix(4))
  }
  static func ends(_ text:String) -> Bool {
    let key = text.lowercased().replacingOccurrences(of:"’",with:"'")
      .trimmingCharacters(in:.punctuationCharacters.union(.whitespacesAndNewlines))
    return ["stop","stop listening","end conversation","that's all","thats all","that is all",
            "that’s it","that's it","all done","i'm done","i am done","goodbye","bye",
            "no thanks","no thank you","thanks","thank you","cancel","never mind","nevermind"].contains(key)
  }
}
