import Foundation

struct SearchHit: Sendable {
  let url: URL
  let title: String
  let excerpt: String
}

private final class SearchFeed: NSObject, XMLParserDelegate {
  var hits = [SearchHit]()
  private var fields = [String:String]()
  private var field = ""
  private var inside = false
  func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
              qualifiedName: String?, attributes: [String:String]) {
    if name == "item" { fields = [:]; inside = true }
    field = name
  }
  func parser(_ parser: XMLParser, foundCharacters string: String) {
    if inside && ["title","description","link"].contains(field) {
      fields[field, default:""] += string
    }
  }
  func parser(_ parser: XMLParser, foundCDATA data: Data) {
    self.parser(parser,foundCharacters:String(decoding:data,as:UTF8.self))
  }
  func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
    field = ""
    guard name == "item" else { return }
    inside = false
    guard hits.count < 10, let raw = fields["link"]?.trim, raw.count < 2000,
          let url = URL(string:raw), url.scheme == "https", url.user == nil, url.password == nil,
          url.port == nil, let host = url.host?.lowercased(), host.contains("."),
          host.range(of:#"^[a-z0-9.-]+\.[a-z]{2,}$"#,options:.regularExpression) != nil,
          !host.hasSuffix(".local"), !host.hasSuffix(".localhost"),
          !hits.contains(where:{$0.url.host == host}),
          let title = fields["title"]?.trim.nonEmpty, let excerpt = fields["description"]?.trim.nonEmpty
    else { return }
    hits.append(SearchHit(url:url,title:String(title.prefix(110)),excerpt:String(excerpt.prefix(520))))
  }
}

enum WebFallback {
  static var enabled:Bool { LiveAnswers.enabled && UserDefaults.standard.bool(forKey:"autoWebSearch") }

  static func safe(_ question:String) -> Bool {
    let q = question.lowercased().replacingOccurrences(of:"’",with:"'")
    guard (3...220).contains(q.count), !q.contains("\n"),
      q.range(of:#"@|[/\\]|https?:|www\.|[0-9]{6}|[a-z0-9_-]{32}|(?:\d[ .()-]*){9}|\b(i|i'm|i've|my|mine|our|we|me at|us at|ours|passwords?|passcode|token|secret|api key|credentials?|private|confidential|journal|diary|notes?|tasks?|calendar|files?|folder|clipboard|contacts?|e-?mail|address|phone|account|ssn|medical|patient|diagnosis|bank|credit card|passport|location|nearby|remind|remember)\b"#,options:.regularExpression) == nil
    else { return false }
    return true
  }
  static func eligible(_ question:String) -> Bool {
    guard safe(question) else { return false }
    return QuestionLanguage.clean(question).lowercased().range(of:#"^(?:hey axon[, ]+)?(?:what|who|why|where|which|how|when|whose|is|are|can|could|will|was|were|did|do|does|has|have|tell me about|explain|describe|compare|define|latest|current)\b"#,options:.regularExpression) != nil
      || question.trim.hasSuffix("?")
  }
  static func keywords(_ question:String) -> String {
    // Keep entities, dates and negation. RSS results often lose the topic with full spoken questions.
    let filler:Set<String> = ["what","whats","who","which","where","why","how","when","whose","is","the","a","an","are","was","were","current","of","please","explain","describe","does","do","did","has","have"]
    let terms = question.replacingOccurrences(of:"’",with:"'").replacingOccurrences(of:#"(?i)'s\b"#,with:"",options:.regularExpression)
      .split(whereSeparator:{$0.isWhitespace}).map { String($0).trimmingCharacters(in:CharacterSet(charactersIn:"?!,.")) }
      .filter{ !$0.isEmpty && !filler.contains($0.lowercased()) }
    return terms.isEmpty ? question : terms.joined(separator:" ")
  }
  static func fresh(_ q:String) -> Bool {
    let key = q.lowercased().replacingOccurrences(of:#"\b(?:electric|electrical|ocean|direct|alternating|water) currents?\b|\bcurrent (?:flow|density|electricity)\b"#,with:"",options:.regularExpression)
    return key.range(of:#"\b(current|currently|latest|today|yesterday|tomorrow|this (week|month|year)|right now|recent|recently|newest|upcoming|live score|price now|as of)\b"#, options:.regularExpression) != nil
  }
  static func unsure(_ answer:String?) -> Bool {
    guard let value = answer?.trim.nonEmpty else { return true }
    let key = value.lowercased().replacingOccurrences(of:"’",with:"'")
    return key.contains("search_needed") || key.range(of:#"\b(i (?:don't|do not|can't|cannot|couldn't|can not) (?:know|have|verify|provide|find|access|confirm|determine|answer)|i'm (?:not sure|unsure|unable)|i am (?:not sure|unsure|unable)|beyond my knowledge|no (?:live|real.time|current) access|knowledge cutoff|not enough information|unable to verify)\b"#, options:.regularExpression) != nil
  }
  static func parse(_ data:Data) throws -> [SearchHit] {
    guard data.count <= 2_000_000, !String(decoding:data,as:UTF8.self).lowercased().contains("<!doctype") else { throw URLError(.cannotParseResponse) }
    let parser = XMLParser(data:data), feed = SearchFeed()
    parser.shouldResolveExternalEntities = false
    parser.delegate = feed
    guard parser.parse(), !feed.hits.isEmpty else { throw URLError(.resourceUnavailable) }
    return Array(feed.hits.prefix(10))
  }

  static func relevant(_ hits:[SearchHit],to question:String) -> [SearchHit] {
    let tokens = Set(keywords(question).lowercased().split(whereSeparator:{ !$0.isLetter && !$0.isNumber }).filter{$0.count >= 2})
    guard !tokens.isEmpty else { return [] }
    let scored = hits.enumerated().compactMap { index, hit -> (Int,Int,SearchHit)? in
      let title = hit.title.lowercased()
      let body = title + " " + hit.excerpt.lowercased()
      let found = tokens.filter { body.contains($0) }
      guard found.count >= min(2,(tokens.count+1)/2) else {return nil}
      return (found.count + found.filter{title.contains($0)}.count,index,hit)
    }
    return scored.sorted{ $0.0 == $1.0 ? $0.1 < $1.1 : $0.0 > $1.0 }.prefix(3).map{$0.2}
  }

  @MainActor static func answer(_ raw:String,spoken:Bool,prior:String? = nil,localOnly:Bool = false,spokenContext:String? = nil,progress:()->Void) async -> (String,LiveResult?) {
    let question = QuestionLanguage.clean(raw)
    if let answer = QuickAnswer.answer(question) { return (answer,nil) }
    let settings = UserDefaults.standard
    let localOn = settings.bool(forKey:"localVoiceAnswers")
    let context = spokenContext ?? (settings.bool(forKey:"localFollowContext") ? prior : nil)
    let contextual = QuestionLanguage.followUp(question)
    let automatic = !localOnly && spokenContext == nil && enabled && eligible(raw) && safe(question) && !(contextual && context != nil)
    let current = fresh(question) && !(contextual && context != nil && !eligible(raw))
    if contextual && context == nil && ["why","how so","tell me more","explain that","explain it","explain that more simply","give me an example"].contains(question.lowercased().trimmingCharacters(in:.punctuationCharacters)) {
      return ("Which topic do you mean? Name it, or enable follow-ups in Memory Center.",nil)
    }
    var local:String?
    var offline = false
    if localOn && !current {
      do { local = try await LocalAnswers.shared.answer(question,spoken:spoken,prior:context) }
      catch { offline = true }
    }
    guard !Task.isCancelled else { return ("Cancelled.",nil) }
    if let local, !unsure(local), !current { return (local,nil) }
    if automatic && enabled {
      progress()
      let result = await search(question,spoken:spoken,automatic:true)
      guard !Task.isCancelled else { return ("Cancelled.",nil) }
      if result.url != nil || current || !localOn || offline { return (result.spoken,result) }
    }
    if current {
      if localOnly {return ("Please repeat the full question with Hey AXON so I can check live sources.",nil)}
      if !enabled {return ("For current information, enable Internet lookups and Search when unsure in Voice and startup.",nil)}
      return ("I kept this on your Mac. Try asking for just the public topic and date.",nil)
    }
    if offline { return ("The local model didn’t respond. Check the Gemma installation or try again in a moment.",nil) }
    if !localOn { return ("Enable local answers in Voice and startup to ask general questions on this Mac.",nil) }
    if let retry = try? await LocalAnswers.shared.answer(question,spoken:spoken,prior:context,retry:true),
       !retry.lowercased().contains("search_needed") { return (retry,nil) }
    return ("Could you name the topic and the specific detail you want explained?",nil)
  }

  @MainActor static func search(_ question:String,spoken:Bool,automatic:Bool) async -> LiveResult {
    func allowed() -> Bool { LiveAnswers.enabled && (!automatic || enabled) && !Task.isCancelled }
    guard allowed(),safe(question) else { return .notice("That query stayed on this Mac. Try a short public topic without personal details.") }
    do {
      let data = try await LiveAnswers.fetch("https://www.bing.com/search",["format":"rss","q":keywords(question)])
      let hits = relevant(try parse(data),to:question)
      guard !hits.isEmpty else { throw URLError(.resourceUnavailable) }
      guard allowed() else { return .notice("Search stopped.") }
      let excerpts = hits.enumerated().map { "[\($0.offset+1)] \($0.element.title) · \($0.element.excerpt)" }.joined(separator:"\n")
      var answer = "Related result from " + (hits[0].url.host ?? "search") + " · " + hits[0].excerpt
      if UserDefaults.standard.bool(forKey:"localVoiceAnswers"),
         let summary = try? await LocalAnswers.shared.answer(question,spoken:spoken,evidence:excerpts),
         !unsure(summary), !summary.contains("://") {
        answer = "Web summary · " + summary
      }
      guard allowed() else { return .notice("Search stopped.") }
      return LiveResult(text:answer,source:"Bing",url:hits[0].url,hits:hits)
    } catch {
      guard allowed() else { return .notice("Search stopped.") }
      let topic = QuestionLanguage.definition(question) ?? keywords(question)
      let request:LiveRequest = fresh(question) ? .news(topic) : .wiki(topic)
      if let result = try? await LiveAnswers.lookup(request), allowed(), let url = result.url,
         !relevant([SearchHit(url:url,title:result.source,excerpt:result.text)],to:topic).isEmpty {
        return LiveResult(text:"Related information · "+result.text,source:result.source,url:url)
      }
      return .notice("I couldn’t verify this on the web. Try a different question or check your connection.")
    }
  }
}
