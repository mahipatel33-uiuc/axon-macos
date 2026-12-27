import Foundation
import Testing
@testable import AXON

@Test func publicQueryTypes() {
  #expect(LiveRequest.parse("What's the weather in Chicago right now?") == .weather("chicago",false))
  #expect(LiveRequest.parse("Weather in London tomorrow") == .weather("london",true))
  #expect(LiveRequest.parse("Convert 25 USD to INR") == .currency(25,"USD","INR"))
  #expect(LiveRequest.parse("What are the latest headlines?") == .news(""))
  #expect(LiveRequest.parse("Latest news about space") == .news("space"))
  #expect(LiveRequest.parse("Look up Mars") == .web("mars"))
  #expect(HandsFree.question("Search the web for Mars") != nil)
}
@Test func noImplicitUpload() {
  for text in ["What day is it?", "What time is it in Tokyo?", "Note latest news",
    "Remind me to check the weather", "What is my schedule?", "Look up my password",
    "Tell me about my private journal", "What is 5 plus 6?", "Search my notes",
    "News about me at person@example.com", "Why is the sky blue?"] {
    #expect(LiveRequest.parse(text) == nil)
  }
}
@Test func safeHeadlines() throws {
  func feed(_ url:String) -> Data {
    Data("<rss><channel><item><title>Test &amp; example</title><link>\(url)</link><pubDate>Wed, 23 Dec 2026 12:00:00 GMT</pubDate></item></channel></rss>".utf8)
  }
  let now = ISO8601DateFormatter().date(from:"2026-12-23T13:00:00Z")!
  let good = feed("https://news.google.com/test")
  let result = try LiveAnswers.parseFeed(good,now:now)
  #expect(result.text.contains("Test & example"))
  #expect(throws:Error.self) { try LiveAnswers.parseFeed(good,now:now.addingTimeInterval(8*86400)) }
  #expect(throws:Error.self) { try LiveAnswers.parseFeed(feed("file:///tmp/example"),now:now) }
}
