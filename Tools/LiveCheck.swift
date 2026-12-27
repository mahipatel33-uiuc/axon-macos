import Foundation
@main struct LiveCheck {
  static func main() async throws {
    for query in ["Weather in Chicago", "Weather in Tokyo tomorrow", "100 usd to eur", "latest news", "news about technology","Wikipedia Moon","Look up NASA"] {
      guard let request = LiveRequest.parse(query) else { print("Missing",query); continue }
      do {
        let answer = try await LiveAnswers.lookup(request)
        print(query,answer.source,answer.text.prefix(120))
      } catch { print(query,error) }
    }
  }
}
