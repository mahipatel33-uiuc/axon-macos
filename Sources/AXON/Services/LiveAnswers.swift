import Foundation

struct LiveResult: Sendable {
  let text:String
  let source:String
  let url:URL?
  var secondURL:URL? = nil
  var hits:[SearchHit] = []
  let checked = Date()
  var spoken:String { String(text.components(separatedBy:"\n").first!.prefix(320)) }
  static func notice(_ message:String) -> Self { Self(text:message,source:"",url:nil) }
}

enum LiveRequest:Equatable {
  case weather(String,Bool), news(String), wiki(String), web(String), currency(Double,String,String), clarify(String)

  static func parse(_ raw:String) -> Self? {
    let q = raw.lowercased().replacingOccurrences(of:"’",with:"'")
      .replacingOccurrences(of:#"^(?:hey axon[, ]+)?(?:please |can you |could you )?"#,with:"",options:.regularExpression)
      .trimmingCharacters(in:.whitespacesAndNewlines.union(CharacterSet(charactersIn:"?.!")))
    guard q.count <= 200 else { return nil }
    // Match specific public requests only. Do not upload arbitrary command drafts.
    guard q.range(of:#"\b(my|mine|our|me at|password|secret|token|journal|notes|email|address|medical|private|account|api key)\b|@|https?://|[0-9]{7}"#,options:.regularExpression) == nil else { return nil }
    if ["note ", "task ", "save ", "open ", "add ", "remember ", "remind ", "journal ", "run ", "start ", "review ", "incubate ", "search my "].contains(where:q.hasPrefix) { return nil }
    if let m = q.wholeMatch(of:#/(?:convert |how much is |what is |what's )?([0-9]+(?:\.[0-9]+)? )?([a-z]{3}) (?:to|in|into) ([a-z]{3})/#) {
      let amount = m.1.flatMap { Double(String($0).trim) } ?? 1
      let a = m.2.uppercased(), b = m.3.uppercased()
      if Locale.Currency.isoCurrencies.contains(where:{$0.identifier == a}),
         Locale.Currency.isoCurrencies.contains(where:{$0.identifier == b}), amount.isFinite {
        return .currency(amount,a,b)
      }
    }
    if let m = q.wholeMatch(of:#/(?:is it raining|will it rain|how hot is it|how cold is it) in ([a-z .'-]+?)( tomorrow| today| right now)?/#) {
      return .weather(String(m.1),m.2 == " tomorrow")
    }
    if let m = q.wholeMatch(of:#/(?:(?:what(?:'s|s| is)|how(?:'s|s| is)|show me|tell me|give me|check) )?(?:the )?(?:current |today's |tomorrow's )?(?:weather(?: forecast)?|forecast|temperature)(?: like)?(?: today| tomorrow)?(?: in| for| at)?(?: (.+))?/#) {
      let place = String(m.1 ?? "").replacingOccurrences(of:#"(?:^| )(?:right now|now|tomorrow|today|please)$"#,with:"",options:.regularExpression).trim
      guard !["","here","near me","outside","like"].contains(place), place.count <= 65,
            place.range(of:#"^[\p{L} .'-]+$"#,options:.regularExpression) != nil else {
        return .clarify("Which city? Try “Weather in Chicago”.")
      }
      return .weather(place,q.contains("tomorrow"))
    }
    for prefix in ["search the web for ","search web for ","search online for ","look online for ","web search ","check online for ","look up "] where q.hasPrefix(prefix) {
      return .web(String(q.dropFirst(prefix.count)))
    }
    for prefix in ["wikipedia ","search wikipedia for "] where q.hasPrefix(prefix) {
      return .wiki(String(q.dropFirst(prefix.count)))
    }
    if let m = q.wholeMatch(of:#/(?:(?:what's|whats|what is|what are|show me|tell me|give me|read me) )?(?:the )?(?:today's |todays |latest |breaking |top |current )?(?:news|headlines)(?: headlines)?(?: today| right now)?(?: (?:about|on|in|for|from) (.+))?/#) {
      return .news(String(m.1 ?? ""))
    }
    if let m = q.wholeMatch(of:#/(?:the )?(?:latest |breaking |today's )?([a-z ]{2,42}) (?:news|headlines)(?: today)?/#) {
      return .news(String(m.1))
    }
    if let m = q.wholeMatch(of:#/(?:what's|what is|whats|give me|show me) (?:the )?latest (?:on|about|updates? on) (.+)/#) {
      return .news(String(m.1))
    }
    if let m = q.wholeMatch(of:#/(?:who is|who's) (?:the )?(?:current |new )(.+)/#) { return .web(String(m.1)) }
    if q.range(of:#"^(?:who (?:won|is winning)|what (?:happened|is the latest)|what's happening|what is happening) .+"#,options:.regularExpression) != nil {
      return .news(q)
    }
    return nil
  }
}

private final class Feed: NSObject, XMLParserDelegate {
  var items = [(title:String,date:Date,url:URL)]()
  private var current:[String:String]?
  private var field = ""
  private let formatter:DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
    return f
  }()
  func parser(_ parser:XMLParser,didStartElement name:String,namespaceURI:String?,qualifiedName:String?,attributes:[String:String]) {
    if name == "item" { current = [:] }
    field = name
  }
  func parser(_ parser:XMLParser,foundCharacters string:String) {
    if current != nil && ["title","link","pubDate"].contains(field) { current?[field,default:""] += string }
  }
  func parser(_ parser:XMLParser,foundCDATA data:Data) {
    self.parser(parser,foundCharacters:String(decoding:data,as:UTF8.self))
  }
  func parser(_ parser:XMLParser,didEndElement name:String,namespaceURI:String?,qualifiedName:String?) {
    field = ""
    guard name == "item" else { return }
    defer { current = nil }
    guard let title = current?["title"]?.trim, !title.isEmpty,
      let date = formatter.date(from:current?["pubDate"]?.trim ?? ""),
      let url = URL(string:current?["link"]?.trim ?? ""),url.scheme == "https",
      ["news.google.com","www.bbc.com","www.bbc.co.uk"].contains(url.host ?? "") else { return }
    items.append((String(title.prefix(220)),date,url))
  }
}

private final class FixedHost: NSObject, URLSessionTaskDelegate {
  func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,
                  newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void) {
    completionHandler(nil)
  }
}

enum LiveAnswers {
  static var enabled: Bool { UserDefaults.standard.bool(forKey:"livePublicAnswers") }
  static func fetch(_ endpoint:String,_ fields:[String:String]) async throws -> Data {
    var parts = URLComponents(string:endpoint)!
    if !fields.isEmpty { parts.queryItems = fields.sorted{$0.key<$1.key}.map { URLQueryItem(name:$0.key,value:$0.value) } }
    guard let url = parts.url else { throw URLError(.badURL) }
    let config = URLSessionConfiguration.ephemeral
    config.httpCookieStorage = nil
    config.urlCache = nil
    config.urlCredentialStorage = nil
    config.timeoutIntervalForResource = 15
    let session = URLSession(configuration:config,delegate:FixedHost(),delegateQueue:nil)
    defer { session.invalidateAndCancel() }
    var request = URLRequest(url:url)
    request.setValue("AXON/2.4 personal macOS assistant",forHTTPHeaderField:"User-Agent")
    let (data,response) = try await session.data(for:request)
    guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 2_000_000 else { throw URLError(.badServerResponse) }
    try Task.checkCancellation()
    return data
  }
  static func resolve(_ request:LiveRequest,spoken:Bool = false) async -> LiveResult {
    guard enabled else { return .notice("Internet lookups are off. Enable them in Profile → Voice and startup.") }
    do {
      if case .web(let topic) = request {
        return await WebFallback.search(topic,spoken:spoken,automatic:false)
      }
      let result = try await lookup(request)
      guard enabled else { return .notice("Internet lookups are off.") }
      return result
    } catch {
      return .notice("I couldn’t verify a current result. Check your connection or try a different search.")
    }
  }
  static func lookup(_ request:LiveRequest) async throws -> LiveResult {
    switch request {
    case .clarify(let message): return .notice(message)
    case .weather(let place,let tomorrow): return try await weather(place,tomorrow)
    case .currency(let amount,let from,let to):
      if from == to { return .notice("Both amounts use the same currency.") }
      struct Rates:Decodable { let date:String; let rates:[String:Double] }
      let data = try await fetch("https://api.frankfurter.dev/v1/latest",["base":from,"symbols":to])
      let result = try JSONDecoder().decode(Rates.self,from:data)
      guard let rate = result.rates[to] else { throw URLError(.cannotParseResponse) }
      let converted = (amount*rate).formatted(.number.precision(.fractionLength(2...6)))
      return LiveResult(text:"\(amount.formatted()) \(from) is about \(converted) \(to). Reference rate for \(result.date).",source:"Frankfurter",url:URL(string:"https://api.frankfurter.dev/v1/latest?base=\(from)&symbols=\(to)"))
    case .news(let topic): return try await news(topic)
    case .wiki(let topic): return try await wiki(topic)
    case .web(let topic):
      async let recent = try? news(topic)
      async let reference = try? wiki(topic)
      let (headlines,article) = await (recent,reference)
      try Task.checkCancellation()
      if let article, let headlines {
        return LiveResult(text:article.text+"\n\nRecent coverage · "+headlines.text,source:"Wikipedia · CC BY-SA",url:article.url,secondURL:headlines.url)
      }
      if let match = article ?? headlines { return match }
      throw URLError(.resourceUnavailable)
    }
  }
  private static func weather(_ place:String,_ tomorrow:Bool) async throws -> LiveResult {
    struct City:Decodable { let name:String; let latitude,longitude:Double; let country,admin1:String? }
    struct Places:Decodable { let results:[City]? }
    struct Current:Decodable { let time:String; let temperature_2m:Double; let weather_code:Int }
    struct Daily:Decodable { let time:[String]; let temperature_2m_max,temperature_2m_min:[Double]; let weather_code:[Int] }
    struct Forecast:Decodable { let current:Current; let daily:Daily; let timezone_abbreviation:String }
    let data = try await fetch("https://geocoding-api.open-meteo.com/v1/search",["name":place,"count":"1","language":"en"])
    guard let city = try JSONDecoder().decode(Places.self,from:data).results?.first else { return .notice("I couldn’t find that city. Try the city name on its own.") }
    let values = try await fetch("https://api.open-meteo.com/v1/forecast",[
      "latitude":String(city.latitude),"longitude":String(city.longitude),"timezone":"auto","forecast_days":"2",
      "current":"temperature_2m,weather_code","daily":"temperature_2m_max,temperature_2m_min,weather_code"])
    let f = try JSONDecoder().decode(Forecast.self,from:values)
    let label = [city.name,city.admin1 == city.name ? nil : city.admin1,city.country].compactMap{$0}.joined(separator:", ")
    func degrees(_ n:Double) -> String { "\(Int(n.rounded()))°C (\(Int((n*1.8+32).rounded()))°F)" }
    func sky(_ n:Int) -> String {
      switch n {
      case 0:return "clear"
      case 1,2:return "partly cloudy"
      case 3:return "overcast"
      case 45,48:return "fog"
      case 51...57:return "drizzle"
      case 61...67,80...82:return "rain"
      case 71...77,85,86:return "snow"
      case 95...99:return "thunderstorms"
      default:return "conditions unavailable"
      }
    }
    let text:String
    if tomorrow {
      let d = f.daily
      guard min(d.time.count,d.weather_code.count,d.temperature_2m_max.count,d.temperature_2m_min.count) > 1 else { throw URLError(.cannotParseResponse) }
      text = "Tomorrow in \(label), \(sky(d.weather_code[1])), low \(degrees(d.temperature_2m_min[1])), high \(degrees(d.temperature_2m_max[1])). Forecast for \(d.time[1])."
    } else {
      text = "\(label) · \(sky(f.current.weather_code)), \(degrees(f.current.temperature_2m)). As of \(f.current.time.replacingOccurrences(of:"T",with:" ")) \(f.timezone_abbreviation)."
    }
    return LiveResult(text:text,source:"Open-Meteo",url:URL(string:"https://open-meteo.com/"))
  }
  static func parseFeed(_ data:Data,now:Date = Date()) throws -> LiveResult {
    let parser = XMLParser(data:data), feed = Feed()
    parser.shouldResolveExternalEntities = false
    parser.delegate = feed
    guard parser.parse() else { throw URLError(.cannotParseResponse) }
    let recent = feed.items.filter { $0.date <= now.addingTimeInterval(600) && $0.date >= now.addingTimeInterval(-7*86400) }.sorted { $0.date > $1.date }
    guard let first = recent.first else { throw URLError(.resourceUnavailable) }
    let text = recent.prefix(3).map { $0.title+" · "+$0.date.formatted(date:.abbreviated,time:.shortened) }.joined(separator:"\n")
    return LiveResult(text:text,source:first.url.host == "news.google.com" ? "Google News · first story" : "BBC News · first story",url:first.url)
  }
  private static func news(_ topic:String) async throws -> LiveResult {
    if topic.isEmpty {
      return try parseFeed(await fetch("https://feeds.bbci.co.uk/news/world/rss.xml",[:]))
    }
    return try parseFeed(await fetch("https://news.google.com/rss/search",["q":topic+" when:7d","hl":"en-US","gl":"US","ceid":"US:en"]))
  }
  private static func wiki(_ topic:String) async throws -> LiveResult {
    struct Page:Decodable { let title:String; let extract:String?; let pageid:Int; let index:Int? }
    struct Search:Decodable { struct Query:Decodable { let pages:[Page] }; let query:Query? }
    let data = try await fetch("https://en.wikipedia.org/w/api.php",["format":"json","formatversion":"2","action":"query","generator":"search","gsrsearch":topic,"gsrlimit":"3","prop":"extracts","exintro":"1","explaintext":"1","exchars":"550","exlimit":"3"])
    let pages = try JSONDecoder().decode(Search.self,from:data).query?.pages ?? []
    guard let page = pages.sorted(by:{ ($0.index ?? 99) < ($1.index ?? 99) }).first(where:{$0.extract?.trim.isEmpty == false}), let text = page.extract else { throw URLError(.resourceUnavailable) }
    return LiveResult(text:page.title+" · "+text.trim,source:"Wikipedia · CC BY-SA",url:URL(string:"https://en.wikipedia.org/?curid=\(page.pageid)"))
  }
}
