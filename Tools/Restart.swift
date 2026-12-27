import Foundation

@main struct RestartCheck {
  static func main() throws {
    let store = LocalStore(URL(fileURLWithPath: CommandLine.arguments[2]))
    switch CommandLine.arguments[1] {
    case "write":
      precondition(!FileManager.default.fileExists(atPath: store.url.path))
      var d = Memory()
      let start = Date()
      d.saveTask(.init(title: "Restart test", category: "Reading"), at: start)
      d.tasks[0].deadline = start; d.tasks[0].details = "Persist me"; d.tasks[0].activeSeconds = 42
      d.categories = ["Reading"]; d.tasks[0].steps = [TaskStep(title:"Read",done:true)]
      d.policy.memory=true; _ = d.remember(PersonalFact(text:"Restart fixture",kind:.goal))
      d.active = FocusSession(task: d.selected, category: "Reading", length: 300, start: start)
      d.notes = [QuickNote(text: "Test note")]
      try store.save(d)
    case "pause":
      var d = try store.load()
      precondition(d.current?.title == "Restart test" && d.notes.first?.text == "Test note")
      precondition(d.active?.task == d.current?.id)
      let now = Date()
      d.active?.pause(now)
      precondition((d.active?.elapsed ?? 0) >= 1)
      try store.save(d)
    case "verify":
      let d = try store.load()
      guard let active = d.active else { fatalError("Missing timer") }
      precondition(d.current?.details == "Persist me" && d.current?.deadline != nil && d.current?.steps.first?.done == true)
      precondition(d.current?.activeSeconds == 42 && d.categories == ["Reading"])
      precondition(d.personal?.first?.text=="Restart fixture" && d.policy.memory)
      precondition(active.start == nil && active.worked(Date()) == active.elapsed)
      try store.erase()
      precondition(!FileManager.default.fileExists(atPath: store.url.path))
      print("Cross-process restart, pause and deletion passed")
    default: fatalError("Unknown test phase")
    }
  }
}
