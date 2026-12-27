import Foundation
import Testing
@testable import AXON

@Test func webPrivacyAndIntent() {
  for q in ["Where is my project?", "What is the API key?", "What is in our notes?",
            "Who owns this email foo@example.com?", "What is in /Users/draft?",
            "Call this number 123 456 7890?", "What is my latest calendar event?", "What is a secret token?",
            "Task finish report", "Open Safari", "Remember to study"] {
    #expect(!WebFallback.eligible(q))
  }
  #expect(WebFallback.eligible("What is NASA's Artemis program?"))
  #expect(WebFallback.fresh("Which companies are currently launching rockets?"))
  #expect(!WebFallback.fresh("Why is the sky blue?"))
}
@Test func uncertaintyDetection() {
  for reply in [nil,"", "SEARCH_NEEDED","I don’t know.","I'm not sure about that.",
                "I cannot verify that.","That is beyond my knowledge."] as [String?] {
    #expect(WebFallback.unsure(reply))
  }
  #expect(!WebFallback.unsure("The answer is Paris."))
}
@Test func webSearchSnippets() throws {
  func item(_ url:String) -> String {
    "<item><title>Space</title><link>\(url)</link><description>Moon &amp; Mars</description></item>"
  }
  let data = Data(("<rss><channel>" + ["file:///tmp/abc","http://test.com","https://127.0.0.1",
    "https://trusted.org@evil.org","https://www.nasa.gov/a","https://www.nasa.gov/b","https://www.esa.int"].map(item).joined() + "</channel></rss>").utf8)
  let hits = try WebFallback.parse(data)
  #expect(hits.count == 2)
  #expect(hits.first?.excerpt == "Moon & Mars")
  #expect(hits.first?.url.host == "www.nasa.gov")
  #expect(throws:Error.self) { try WebFallback.parse(Data("<!DOCTYPE test><rss/>".utf8)) }
}

@Test func webKeywords() {
  #expect(WebFallback.keywords("What is NASA’s current Artemis program?") == "NASA Artemis program")
  #expect(WebFallback.keywords("When is the 2028 Olympics?") == "2028 Olympics")
  #expect(WebFallback.keywords("Why is Pluto not a planet?") == "Pluto not planet")
}

@MainActor @Test func unavailableModelWebProbe() async throws {
  guard ProcessInfo.processInfo.environment["AXON_WEB_TEST"] == "1" else { return }
  UserDefaults.standard.register(defaults:["autoWebSearch":true,"livePublicAnswers":true,"localVoiceAnswers":false])
  var searched = false
  let (_,result) = await WebFallback.answer("What is NASA’s Artemis program?",spoken:true) { searched = true }
  #expect(searched)
  #expect(result?.hits.first?.url.host == "www.nasa.gov")
  #expect(result?.spoken.lowercased().contains("artemis") == true)
  let (_,privateResult) = await WebFallback.answer("What is my private code?",spoken:false) { Issue.record("Private query attempted a search") }
  #expect(privateResult == nil)
}

@Test func rankRelevantSources() {
  let a = SearchHit(url:URL(string:"https://example.org")!,title:"Sailing",excerpt:"Waves")
  let b = SearchHit(url:URL(string:"https://example.edu")!,title:"Action potential",excerpt:"Neuronal activity")
  #expect(WebFallback.relevant([a,b],to:"What is a action potential").map(\.title) == ["Action potential"])
  #expect(!WebFallback.fresh("What is electric current?"))
  #expect(WebFallback.fresh("What is the current price of fuel?"))
  #expect(WebFallback.eligible("Please explain photosynthesis"))
  #expect(!WebFallback.eligible("Please explain my journal"))
}
@Test @MainActor func studyAnswersNeedNoSearch() async {
  for spoken in [true,false] {
    let (text,live) = await WebFallback.answer("What is a action potential",spoken:spoken) { Issue.record("Unexpected search") }
    #expect(text.contains("potassium"))
    #expect(live == nil)
    let (_,sensitive) = await WebFallback.answer("What is the latest news today?",spoken:spoken,localOnly:true) { Issue.record("Unconfirmed transcript left the device") }
    #expect(sensitive == nil)
  }
}
