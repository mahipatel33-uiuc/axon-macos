import Foundation

enum ReflectionMode: String, CaseIterable, Codable {
  case vent = "Just let me vent"
  case encourage = "Positive encouragement"
  case suggest = "Constructive suggestions"
  case perspective = "Alternative perspectives"
  case organize = "Thought organization"
  case questions = "Guided reflection questions"
  case conflict = "Explore a conflict"
  case closure = "Closing Reflection"
}
struct Annotation: Identifiable, Equatable {
  let id = UUID()
  var heading: String
  var text: String
  init(_ heading: String, _ text: String) {
    self.heading = heading
    self.text = text
  }
}
struct ReflectionInsert {
  var title: String
  var sections: [Annotation]
  var safety = false
}
enum JournalLanguage {
  static func statements(_ text: String) -> [String] {
    var parts = [String]()
    var line = ""
    for c in text {
      line.append(c)
      if ".!?\n".contains(c) {
        if !line.trim.isEmpty { parts.append(line.trim) }
        line = ""
      }
    }
    if !line.trim.isEmpty { parts.append(line.trim) }
    return parts
  }
  static func matches(_ line: String, _ fragments: [String]) -> Bool {
    let lower = line.lowercased().replacingOccurrences(of: "’", with: "'")
    return fragments.contains { lower.contains($0) }
  }
  static func first(_ lines: [String], _ fragments: [String]) -> String? {
    lines.first { matches($0, fragments) }
  }
  static let priorities = [
    "i want", "i need", "i value", "my priority", "important to me", "matters to me", "i care",
    "i hope",
  ]
  static let emotions = [
    "i feel", "i felt", "i'm feeling", "i am feeling", "i'm sad", "i'm happy", "i'm angry",
    "i'm anxious",
  ]
  static let realizations = [
    "i realized", "i realised", "i learned", "i noticed", "i understand", "i discovered",
    "it dawned",
  ]
  static let beyond = [
    "can't control", "cannot control", "outside my control", "out of my hands", "not up to me",
  ]
  static let agency = ["i can ", "i could ", "i choose", "i will ", "my choice", "i'm able to"]
}
enum DecompressionEngine {
  static func sections(_ lines: [String]) -> [Annotation] {
    var groups = [String: [String]]()
    let headings = [
      "Feelings I named", "Responsibilities", "Open questions", "Concerns", "Within my influence",
      "Outside my control", "Possible next steps", "Other thoughts",
    ]
    for line in lines {
      let i: Int
      if line.contains("?") {
        i = 2
      } else if JournalLanguage.matches(line, JournalLanguage.beyond) {
        i = 5
      } else if JournalLanguage.matches(line, JournalLanguage.emotions) {
        i = 0
      } else if JournalLanguage.matches(
        line, ["have to", "need to", "must ", "responsible", "due "])
      {
        i = 1
      } else if JournalLanguage.matches(line, ["worry", "worried", "concern", "afraid", "scared"]) {
        i = 3
      } else if JournalLanguage.matches(
        line, ["next step", "tomorrow", "plan to", "i will", "i'll"])
      {
        i = 6
      } else if JournalLanguage.matches(line, JournalLanguage.agency) {
        i = 4
      } else {
        i = 7
      }
      groups[headings[i], default: []].append(line)
    }
    let result = headings.compactMap { h in
      groups[h].map { Annotation(h, $0.joined(separator: "\n")) }
    }
    return result.isEmpty
      ? [Annotation("My thoughts", "What would you like to put down here?")] : result
  }
}
enum ConflictExplorer {
  static func sides(_ lines: [String]) -> [Annotation] {
    var options = [String]()
    for line in lines {
      if let separator = [" but ", " yet ", " on the other hand, ", " versus ", " vs. "].compactMap(
        { line.range(of: $0, options: .caseInsensitive) }).first
      {
        options = [String(line[..<separator.lowerBound]), String(line[separator.upperBound...])]
        break
      }
      if JournalLanguage.matches(line, JournalLanguage.priorities) { options.append(line) }
    }
    return (0..<2).map { i in
      let point =
        options.indices.contains(i) ? options[i] : "What other wish or value belongs here?"
      return Annotation(
        i == 0 ? "One perspective" : "Another perspective",
        point + "\n\n"
          + (i == 0
            ? "What would this protect? What might you have to set aside?"
            : "What need is behind this? What would you gain or give up?")
          + "\n\nCould both needs have some room?")
    }
  }
}
enum ClosureEngine {
  static func close(_ lines: [String]) -> [Annotation] {
    let first = JournalLanguage.first
    return [
      Annotation("What I expressed", lines.first ?? "There’s no need to find more words."),
      Annotation(
        "What matters to me",
        first(lines, JournalLanguage.priorities) ?? "What would I like to make room for?"),
      Annotation(
        "Within my influence",
        first(
          lines.filter { !JournalLanguage.matches($0, JournalLanguage.beyond) },
          JournalLanguage.agency) ?? "Is there one choice that is mine to make?"),
      Annotation(
        "What can wait",
        first(lines, JournalLanguage.beyond + ["?"]) ?? "I can leave a question open for now."),
      Annotation(
        "One optional next step",
        first(lines, ["next step", "i plan", "i will", "i'll"])
          ?? "I could name one small thing to revisit, or simply stop here."),
      Annotation(
        "A closing thought",
        "You’ve given this some time. It’s okay to close the book without resolving everything."),
    ]
  }
}
enum JournalIntelligence {
  // This provider receives only a single authorized value. It has no tool or network interface.
  static func reflect(_ e: JournalEntry, mode: ReflectionMode) -> ReflectionInsert {
    let text = e.searchable
    let lines = JournalLanguage.statements(
      e.body.isEmpty && e.experiment != nil ? e.searchable : e.body)
    if JournalLanguage.matches(
      text,
      [
        "kill myself", "end my life", "end it all", "want to hurt", "feel unsafe", "in danger",
        "cut myself", "better off dead", "want to disappear forever", "taking my own life",
        "harm myself", "can't go on living", "suicid", "want to die", "hurt myself", "self-harm",
        "self harm", "hurt someone", "immediate danger", "not safe", "can't stay safe",
        "cannot stay safe", "going to kill", "don't want to live", "took an overdose",
      ])
    {
      return ReflectionInsert(
        title: "Your safety matters",
        sections: [
          Annotation(
            "A moment for support",
            "If this is about what’s happening now, you deserve support from someone who can be with you."
          ),
          Annotation(
            "If you might act soon or are in danger",
            "Contact local emergency services now or go to the nearest emergency department. If you can, move away from anything you might use to cause harm and ask someone you trust to stay with you."
          ),
          Annotation(
            "You can ask for help",
            "You could say “I need someone to stay with me right now.” AXON cannot monitor your safety or contact anyone for you."
          ),
        ], safety: true)
    }
    let excerpt = JournalLanguage.first(lines, JournalLanguage.emotions) ?? lines.first
    var sections = [Annotation]()
    switch mode {
    case .vent:
      sections = [
        Annotation(
          "Space to write",
          "You don’t have to explain or solve this here. You can keep writing, or let the page hold it for now."
        )
      ]
    case .encourage:
      if let excerpt { sections.append(Annotation("In your words", excerpt)) }
      sections.append(
        Annotation(
          "A little kindness",
          "You took a moment to notice what’s going on. Whatever you feel is worth hearing. You can take your time with what comes next."
        ))
    case .suggest:
      let task = JournalLanguage.first(lines, ["need to", "i want", "i plan", "i have to"])
      if let task { sections.append(Annotation("Something you mentioned", task)) }
      sections.append(
        Annotation(
          "If it helps",
          task == nil
            ? "Would it help to write down one thing you need today? There’s no obligation to act on it."
            : "What is the smallest reversible part of this? You could try that first, or decide it can wait."
        ))
    case .perspective:
      if let excerpt { sections.append(Annotation("A thought to consider", excerpt)) }
      sections.append(
        Annotation(
          "Another way to look",
          "What did you observe directly? What else could explain it? How might you respond to a friend who felt this way?"
        ))
    case .questions:
      if let question = lines.first(where: { $0.contains("?") }) {
        sections.append(Annotation("Your question", question))
      }
      sections += [
        Annotation("Notice", "Which part would you most like someone to understand?"),
        Annotation("Choose", "What would feel supportive right now, even if nothing else changes?"),
      ]
    case .organize: sections = DecompressionEngine.sections(lines)
    case .conflict: sections = ConflictExplorer.sides(lines)
    case .closure: sections = ClosureEngine.close(lines)
    }
    return ReflectionInsert(title: mode.rawValue, sections: sections)
  }
}
struct ReplayMoment: Identifiable {
  let entry: JournalEntry
  var id: UUID { entry.id }
  var excerpts: [Annotation] {
    let lines = JournalLanguage.statements(entry.body)
    var items = [Annotation]()
    if !entry.mood.trim.isEmpty { items.append(Annotation("Mood I recorded", entry.mood)) }
    for (label, terms) in [
      ("Priority", JournalLanguage.priorities), ("Feeling I named", JournalLanguage.emotions),
      ("Realization", JournalLanguage.realizations),
    ] {
      if let match = JournalLanguage.first(lines, terms) { items.append(Annotation(label, match)) }
    }
    if items.isEmpty { items.append(Annotation("From the page", String(entry.body.prefix(450)))) }
    return items
  }
}
struct EvolutionReplay {
  let timeline: [ReplayMoment]
  let themes: [String]
  init(_ entries: [JournalEntry]) {
    timeline = entries.sorted { $0.created < $1.created }.map(ReplayMoment.init)
    let stop = Set(
      "with that have what this when just from would could should about feel like really will been there want need think"
        .split(separator: " ").map(String.init))
    var counts = [String: Int]()
    for entry in entries {
      let terms = (entry.body + " " + entry.tags).lowercased().split { !$0.isLetter }.map(
        String.init)
      for t in Set(terms) where t.count >= 4 && !stop.contains(t) { counts[t, default: 0] += 1 }
    }
    themes = counts.keys.filter { counts[$0, default: 0] >= 2 }.sorted {
      counts[$0] == counts[$1] ? $0 < $1 : counts[$0, default: 0] > counts[$1, default: 0]
    }
  }
}
