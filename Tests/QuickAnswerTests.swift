import Foundation
import Testing
@testable import AXON

private func result(_ question:String) -> String {
  let date = ISO8601DateFormatter().date(from:"2024-02-29T23:30:00Z")!
  return QuickAnswer.answer(question, now:date, zone:TimeZone(identifier:"UTC")!,
                            locale:Locale(identifier:"en_US")) ?? ""
}
@Test func dayAndClockVariants() {
  for question in ["What day is it?", "What's today's date?", "What day of the week is today?",
                   "What is today?", "Can you tell me the current date please?", "Day and time", "day/time"] {
    #expect(result(question).contains("Thursday, February 29, 2024"))
    #expect(HandsFree.automatic(question))
  }
  for question in ["Time?", "what's the time right now?", "Tell me the day and time.",
                   "What is the local time here?", "Can you tell me what time it is?"] {
    #expect(result(question).contains("11:30"))
    #expect(HandsFree.question(question) == nil)
  }
}
@Test func rolloverAndZones() {
  #expect(result("What day will it be tomorrow?").contains("Friday, March 1"))
  #expect(result("What day was yesterday?").contains("Wednesday, February 28"))
  #expect(result("What date is it in 7 days?").contains("March 7"))
  #expect(result("What is the day and time in Tokyo?").contains("March 1"))
  #expect(result("What time is it in India?").contains("5:00"))
  #expect(result("What time is it in New York?").contains("6:30"))
}
@Test func localArithmetic() {
  #expect(result("What is 15 percent of 80?") == "12")
  #expect(result("12.5 times 4") == "50")
  #expect(result("23-27") == "-4")
  #expect(result("100 ÷ 0").contains("undefined"))
}
@Test func keepExistingActionsAndQuestions() {
  for text in ["Plan my day", "What is time travel?", "How much time is left?", "Date my notes",
               "What day is Christmas?", "Note the time", "Today", "What is the weather today?"] {
    #expect(result(text).isEmpty)
  }
  #expect(CommandPlan().steps("today") == [.today])
  #expect(CommandPlan().steps("Note what time is it") == [.note("what time is it")])
  #expect(HandsFree.question("Why is the sky blue?") == "Why is the sky blue?")
}

@Test func spokenAndTypedStudyQuestions() {
  for text in ["What is a action potential","What is an action potential?", "Hey AXON, what's an action potential?", "Could you explain action potentials"] {
    let result = QuickAnswer.answer(text)
    #expect(result?.contains("sodium") == true)
    #expect(HandsFree.automatic(text))
    #expect(CommandPlan().steps(text) == [.fact(result ?? "")])
  }
  #expect(QuickAnswer.answer("What is an action potential in a heart cell?") == nil)
  #expect(QuickAnswer.answer("Note what is a neuron") == nil)
  #expect(QuestionLanguage.definition("What is a action potential") == "action potential")
  #expect(QuestionLanguage.followUp("Can you explain that more simply?"))
}
@Test func spokenMultiStepArithmetic() {
  #expect(QuickAnswer.answer("What is 2 plus 3 times 4?") == "14")
  #expect(QuickAnswer.answer("Calculate (2 + 3) * 4") == "20")
  #expect(QuickAnswer.answer("1 - 6 divided by 2") == "-2")
  #expect(QuickAnswer.answer("1 + 7 / (3 - 3)")?.contains("undefined") == true)
  #expect(QuickAnswer.answer("2 + 3 + open Safari") == nil)
  #expect(QuickAnswer.answer("2026-12-24 meeting") == nil)
}
