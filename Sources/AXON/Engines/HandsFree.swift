import Foundation

enum HandsFree {
  static func question(_ text:String) -> String? {
    let plan = CommandPlan().steps(text)
    guard plan.count == 1 else { return nil }
    switch plan[0] {
    case .askModel(let q): return q
    case .unsupported:
      let key = text.trim.lowercased().trimmingCharacters(in:CharacterSet(charactersIn:"!.?"))
      if ["open it","that project","the previous one","remember that","do the same thing tomorrow"].contains(key) { return nil }
      return text.trim.nonEmpty
    default: return nil
    }
  }
  // Only a single, explicitly supported intent may bypass the wake review.
  // Unrecognized text might name a saved routine and always needs review.
  static func automatic(_ text: String) -> Bool {
    let steps = CommandPlan().steps(text)
    guard steps.count == 1 else { return false }
    if case .context(let name) = steps[0], name.hasPrefix("agent "),
       let tool = AgentTool.parse(String(name.dropFirst(6)).lowercased()) {
      return [.next,.small,.fit,.slot,.today,.week,.tomorrow,.compare,.overwhelmed].contains(tool)
    }
    switch steps[0] {
    case .fact, .help, .simple, .normal, .focus(.some),
         .context("hello"), .context("clock"), .context("timer"),
         .context("recap"), .context("plan"), .context("tomorrow"),
         .context("estimate"), .context("friction"), .context("meeting"):
      return true
    default: return false
    }
  }
}

// Only consume words following an explicit two-word call. Discard pre-wake text.
enum WakeCall {
  private static let pattern = try! NSRegularExpression(pattern: #"(?i)\bhey[\s,–—-]+(?:axon|ax[ -]?on|axen|axson|axton|acts on)\b"#)
  static func command(_ speech: String) -> String? {
    let range = NSRange(speech.startIndex..., in:speech)
    guard let last = pattern.matches(in:speech,range:range).last,
          let r = Range(last.range,in:speech) else { return nil }
    return String(speech[r.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
  }
}

// Apple may revise the wake words or omit them in the final result.
// An uncertain turn may answer locally, but can never run actions or search online.
enum WakeUpdate: Equatable {
  case wait, partial(String), complete(String), recover(String), listenAgain
  static func resolve(raw:String, previous:String, final:Bool, failed:Bool) -> Self {
    let explicit = WakeCall.command(raw)
    if !failed, let command = explicit, !command.isEmpty {
      return final ? .complete(command) : .partial(command)
    }
    if !failed && !final { return .wait }
    if explicit == nil && !raw.trim.isEmpty {
      let words = raw.split(whereSeparator: { $0.isWhitespace })
      // Re-align a known question after a spelling change. Never include ambient words.
      let prior = previous.lowercased().split(whereSeparator: { $0.isWhitespace })
      if !prior.isEmpty {
        for start in words.indices.reversed() {
          let suffix = words[start...].joined(separator:" ")
          if suffix.lowercased().hasPrefix(prior.prefix(2).joined(separator:" ")) {
            return .recover(suffix)
          }
        }
      }
      if QuickAnswer.answer(raw) != nil { return .recover(raw) }
      return .listenAgain
    }
    guard let candidate = explicit?.nonEmpty ?? previous.nonEmpty else { return .listenAgain }
    return .recover(candidate)
  }
}
