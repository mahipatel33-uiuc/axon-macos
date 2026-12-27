import Testing
@testable import AXON

@Test func voicePermissionAndCancellation() {
  for denied in 0...2 {
    var gate = VoiceGate()
    let id = gate.begin()
    #expect(!gate.allow(id,microphone:denied != 0,speech:denied != 1,local:denied != 2) == true)
    #expect(!gate.accept(id,authorized:true) == true)
  }
  var gate = VoiceGate()
  let early = gate.begin()
  gate.finish()
  #expect(!gate.allow(early,microphone:true,speech:true,local:true) == true)
  let id = gate.begin()
  #expect(gate.allow(id,microphone:true,speech:true,local:true) == true)
  gate.cancel()
  #expect(!gate.accept(id,authorized:true) == true)
}
@Test func voiceFinalOnlyOnce() {
  var gate = VoiceGate()
  for authorized in [false,true] {
    let id = gate.begin()
    #expect(gate.allow(id,microphone:true,speech:true,local:true) == true)
    gate.finish()
    #expect(gate.accept(id,authorized:authorized) == authorized)
    #expect(!gate.accept(id,authorized:true) == true)
  }
}

import Foundation
@Test func acousticTemplateAndSilence() throws {
  func pattern(_ frequencies:[Double], _ seconds:Double = 0.2) -> [Float] {
    frequencies.flatMap { f in
      (0..<Int(seconds*16000)).map { Float(0.1*sin(2 * Double.pi * f * Double($0)/16000)) }
    } + Array(repeating:0,count:6000)
  }
  var detector = WakeWordDetector()
  #expect(detector.templates.isEmpty)
  let sound = pattern([160,500,950,280])
  let reference = try #require({detector.consume(sound,rate:16000)}())
  #expect(!detector.matches(reference))
  detector.templates = [reference,reference,reference]
  let slower = try #require({detector.consume(pattern([160,500,950,280],0.23),rate:16000)}())
  #expect(detector.matches(slower))
  let other = try #require({detector.consume(pattern([1300,2100,3200,1700]),rate:16000)}())
  #expect(!detector.matches(other))
  let quiet = detector.consume(Array(repeating:0.0001,count:16000),rate:16000)
  #expect(quiet == nil)
  let continuous = detector.consume(pattern([400],3),rate:16000)
  #expect(continuous == nil)
}

@Test func commandPlans() {
  let planner = CommandPlan()
  #expect(planner.steps("Hey AXON, open Codex, restore my previous project, remind me where I left off, and start a 30-minute focus session.") == [.open("Codex"),.restore,.context("recap"),.focus(30)])
  #expect(planner.steps("Note buy milk and open Safari.") == [.note("buy milk and open Safari.")])
  #expect(planner.steps("open my coding workspace") == [.workspace("coding")])
  #expect(planner.steps("Open Safari.") == [.open("Safari")])
  #expect(planner.steps("Delete my documents") == [.unsupported])
  #expect(Access.resolve("missing/../app") == nil)
  #expect(ActionRegistry.rule(.open("Safari")).requiresResourceCheck)
  #expect(ActionRegistry.rule(.restore).requiresResourceCheck)
}

@Test func privateTasksAndPlan() {
  var d = Memory()
  let date = Date(), hidden = UUID()
  d.graph.privateProjects.insert(hidden)
  d.tasks = [.init(title:"A",planned:date),.init(title:"B",planned:date,priority:1),
    .init(title:"Secret",project:hidden,planned:date),.init(title:"Finished",planned:date,done:true)]
  let plan = DayPlan.summary(d,key:"plan",now:date)
  #expect(plan.contains("task · B · AXON task · A"))
  #expect(!plan.contains("Secret") && !plan.contains("Finished"))
  #expect(!DayPlan.summary(d,key:"tomorrow",now:date).contains("task · A"))
  #expect(BehavioralPreference.typical(d) == nil)
  #expect(CommandPlan().steps("How much time should I allow?") == [.context("estimate")])
  #expect(CommandPlan().steps("Show my research space") == [.map("space research")])
  #expect(CommandPlan().steps("Evaluate this idea as an engineer and psychologist.") == [.review("Evaluate this idea as an engineer and psychologist")])
}

@Test func shortConversation() {
  var c = Conversation()
  let t = Date(), id = UUID()
  _ = c.resolve("Open Safari",task:id,now:t)
  let again = c.resolve("Open it",task:id,now:t.addingTimeInterval(2))
  #expect(again == [.open("Safari")])
  let expired = c.resolve("Open it",task:id,now:t.addingTimeInterval(50))
  #expect(expired == [.clarify("Which item do you mean?")])
  _ = c.resolve("Plan my day",task:id,now:t)
  let other = c.resolve("Do the same thing tomorrow",task:nil,now:t)
  #expect(other == [.clarify("Which item do you mean?")])
  #expect(CommandPlan().steps("Ask model compare plans and open Safari") == [.askModel("compare plans and open Safari")])
}

@Test func rejectSharedOnset() {
  let reference = Array(repeating:[Float(1),0],count:45)
  var detector = WakeWordDetector()
  detector.templates = [reference,reference,reference]
  var different = reference
  different[44] = [0,1]
  #expect(!detector.matches(different))
  #expect(detector.matches(reference))
}

@Test func handsFreeRequiresReviewForSideEffects() {
  for text in ["What time is it?", "Hello", "Plan my day", "How much time is left?", "Start a 5 minute focus session"] {
    #expect(HandsFree.automatic(text))
  }
  for text in ["Open Safari","Open journal","Remember this","Note test","Research mode","Run study","Ask model hello","Complete task","Open Codex and focus 20","Set focus 30 minutes","Open it","Delete my documents"] {
    #expect(!HandsFree.automatic(text))
  }
}

@Test func savedWakeProfile() throws {
  let dir = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
  defer { try? FileManager.default.removeItem(at:dir) }
  var d = WakeWordDetector()
  let frame:[Float] = [1] + Array(repeating:0,count:27)
  let sample = Array(repeating:frame,count:30)
  d.templates = [sample,sample,sample]
  d.sensitivity = 0.65
  let store = WakeStore(dir)
  try store.save(WakeProfile(d,guided:true))
  let profile = try #require(try WakeStore(dir).load())
  let restored = try profile.restore()
  #expect(restored.matches(sample))
  #expect(restored.sensitivity == d.sensitivity && profile.guided)
  let mode = try FileManager.default.attributesOfItem(atPath:store.url.path)[.posixPermissions] as? Int
  #expect(mode == 0o600)
  d.templates = [sample]
  #expect(throws: Error.self) { try store.save(WakeProfile(d,guided:false)) }
  try Data("bad".utf8).write(to:store.url)
  #expect(throws: Error.self) { try store.load() }
  try store.forget()
  #expect(try store.load() == nil)
}

@Test func wakeRequiresActiveUnlockedSession() {
  var state = WakeAvailability()
  state.update("lock",blocked:true)
  state.update("sleep",blocked:true)
  state.update("sleep",blocked:false)
  #expect(!state.active)
  state.update("lock",blocked:false)
  #expect(state.active)
}

@Test func questionRoutingIsolation() {
  #expect(HandsFree.question("Why is the sky blue?") == "Why is the sky blue?")
  #expect(HandsFree.question("Ask model explain gravity") == "explain gravity")
  for text in ["Open Safari","Open it","Plan my day","Open journal","Note my idea","Focus 5","What time is it?"] {
    #expect(HandsFree.question(text) == nil)
  }
}

@MainActor @Test func installedModelProbe() async throws {
  guard ProcessInfo.processInfo.environment["AXON_MODEL_TEST"] == "1" else { return }
  defer { LocalAnswers.shared.stop() }
  let reply = try await LocalAnswers.shared.answer("What is the capital of France? Answer in one word.")
  #expect(reply.lowercased().contains("paris"))
}

@Test func handsFreeWakeParsing() {
  #expect(WakeCall.command("hey axon") == "")
  #expect(WakeCall.command("Hey, Axon! What day is it?") == "What day is it")
  #expect(WakeCall.command("Earlier words. Hey ax on, time?") == "time")
  #expect(WakeCall.command("Hey Axon stop. Hey Axon, help!") == "help")
  #expect(WakeCall.command("They axon help") == nil)
  #expect(WakeCall.command("Hey axonal") == nil)
  #expect(WakeCall.command("what is an axon") == nil)
  #expect(HandsFree.automatic("What should I do next?"))
  #expect(!HandsFree.automatic("Remember that I study every Friday"))
}

@Test func wakeRecognitionRevisions() {
  func update(_ text:String,_ previous:String = "what time",final:Bool = false,error:Bool = false) -> WakeUpdate {
    WakeUpdate.resolve(raw:text,previous:previous,final:final,failed:error)
  }
  #expect(update("Hey AXON what time") == .partial("what time"))
  #expect(update("Hey Exxon what time is") == .wait)
  #expect(update("Hey AXON") == .wait)
  #expect(update("Hey AXON what time is it",final:true) == .complete("what time is it"))
  #expect(update("earlier speech Hey Exxon what time is it",final:true) == .recover("what time is it"))
  #expect(update("What time is it",final:true) == .recover("What time is it"))
  #expect(update("","What day is it",error:true) == .recover("What day is it"))
  #expect(update("Hey AXON","",final:true) == .listenAgain)
  #expect(update("cancel",final:true) == .listenAgain)
  #expect(update("","start a timer",error:true) == .recover("start a timer"))
  #expect(QuickAnswer.answer("start a timer") == nil)
}

@Test func exactSpokenTimeRecovery() throws {
  let words = try #require(WakeCall.command("Hey AXON, what time is it?"))
  #expect(words == "what time is it")
  for revision in ["", "What time is it?", "Hey Exxon, what time is it?"] {
    let result = WakeUpdate.resolve(raw:revision,previous:words,final:true,failed:revision.isEmpty)
    guard case .recover(let text) = result else { Issue.record("Clock question lost"); return }
    #expect(QuickAnswer.answer(text)?.hasPrefix("It’s ") == true)
  }
}

@Test func conversationLimitsAndStopPhrases() {
  var thread = VoiceConversation()
  #expect(thread.context == nil)
  for i in 1...5 { thread.append("question number \(i)","answer number \(i)") }
  #expect(thread.context?.contains("number 1") == false)
  #expect(thread.context?.contains("number 2") == true)
  #expect(thread.context?.contains("number 5") == true)
  for stop in ["That's all.", "THAT’S ALL", "Stop listening!", "Never mind","End conversation"] {
    #expect(VoiceConversation.ends(stop))
  }
  #expect(!VoiceConversation.ends("What makes it stop?"))
  #expect(VoiceConversation.window == 12)
}
