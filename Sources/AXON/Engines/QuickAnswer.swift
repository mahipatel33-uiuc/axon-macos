import Foundation

// Only read-only questions are answered here. No expression evaluation or actions.
enum QuickAnswer {
  private static let zones: [String:String] = {
    var result = ["utc":"UTC","gmt":"GMT","india":"Asia/Kolkata","delhi":"Asia/Kolkata",
      "new delhi":"Asia/Kolkata","mumbai":"Asia/Kolkata","ahmedabad":"Asia/Kolkata",
      "bengaluru":"Asia/Kolkata","bangalore":"Asia/Kolkata","kolkata":"Asia/Kolkata",
      "new york city":"America/New_York","nyc":"America/New_York",
      "san francisco":"America/Los_Angeles","seattle":"America/Los_Angeles",
      "los angeles":"America/Los_Angeles","dallas":"America/Chicago","houston":"America/Chicago",
      "boston":"America/New_York","miami":"America/New_York","washington dc":"America/New_York",
      "uk":"Europe/London","japan":"Asia/Tokyo","china":"Asia/Shanghai"]
    for id in TimeZone.knownTimeZoneIdentifiers where id.contains("/") {
      let city = String(id.split(separator:"/").last!).lowercased().replacingOccurrences(of:"_",with:" ")
      if result[city] == nil { result[city] = id }
    }
    return result
  }()

  static func answer(_ input:String, now:Date = Date(), zone:TimeZone = .autoupdatingCurrent,
                     locale:Locale = .autoupdatingCurrent) -> String? {
    guard input.count <= 240 else { return nil }
    if let study = QuestionLanguage.studyAnswer(input) { return study }
    var key = input.lowercased().replacingOccurrences(of:"’",with:"'")
      .replacingOccurrences(of:"'",with:"").replacingOccurrences(of:"&",with:" and ")
      .replacingOccurrences(of:#"[?!,;:]+|\.+$"#,with:" ",options:.regularExpression)
      .split(whereSeparator: { $0.isWhitespace }).joined(separator:" ")
    if let value = arithmetic(key) { return value }
    if key.first?.isNumber == true || key.hasPrefix("(") || key.hasPrefix("-") || ["what is ","whats ","calculate ","how much is "].contains(where:key.hasPrefix) {
      var expression = SpokenCalculation(key)
      if let value = expression.answer() { return value }
    }
    key = key.replacingOccurrences(of:#"^(?:hey )?axon "#,with:"",options:.regularExpression)
    key = key.replacingOccurrences(of:#"\b(day|date|time)/(day|date|time)\b"#,with:"$1 and $2",options:.regularExpression)
    if ["whats today","what is today","what is it today"].contains(key) { key = "what is todays date" }
    if ["whats tomorrow","what is tomorrow","tomorrow"].contains(key) { key = "what day is tomorrow" }
    if ["what was yesterday","yesterday"].contains(key) { key = "what day was yesterday" }
    var target = zone
    var location = ""
    if let split = key.range(of:" in ",options:.backwards) {
      let place = String(key[split.upperBound...])
        .replacingOccurrences(of:#" (?:right now|now|please|today)$"#,with:"",options:.regularExpression)
      if let id = zones[place], let resolved = TimeZone(identifier:id) {
        location = " in " + (["utc","gmt","uk","nyc"].contains(place) ? place.uppercased() : place.capitalized)
        target = resolved
        key = String(key[..<split.lowerBound])
      }
    }
    let words = Set(key.split(separator:" ").map(String.init))
    let clock = words.contains("time")
    let dateWords:Set<String> = ["day","date","weekday","month","year","todays","days","week","daytime"]
    let wantsDate = !words.isDisjoint(with:dateWords)
    guard clock || wantsDate else { return nil }
    let allowed:Set<String> = ["can","could","would","you","please","tell","give","show","say",
      "me","what","whats","which","is","isnt","it","its","the","a","of","now","right","current","rn","exactly","present","kindly","may","hows",
      "currently","exact","local","here","my","and","today","tomorrow","tomorrows","yesterday",
      "yesterdays","was","will","be","on","are","we","in","do","know","have","for","this","time",
      "at","moment","both","as","from","after","before","next","ago","long","daytime","to","get"]
    var calendar = Calendar(identifier:.gregorian)
    calendar.timeZone = target
    var offset = 0
    if words.contains("tomorrow") || words.contains("tomorrows") { offset = key.contains("day after tomorrow") ? 2 : 1 }
    if words.contains("yesterday") || words.contains("yesterdays") { offset = key.contains("day before yesterday") ? -2 : -1 }
    let numbers = words.subtracting(allowed.union(dateWords))
    if !numbers.isEmpty {
      guard numbers.count == 1, let n = Int(numbers.first!), (1...36500).contains(n),
            key.range(of:#"\b[0-9]+ days? (?:from (?:today|now)|ago)$|\bin [0-9]+ days?$"#,options:.regularExpression) != nil else { return nil }
      offset = words.contains("ago") ? -n : n
    }
    guard !(clock && offset != 0) else { return nil }
    guard !["today","my day","this week","my time","this month","my date"].contains(key),
          !key.hasPrefix("show my "), !key.contains("how long"),
          let date = calendar.date(byAdding:.day,value:offset,to:now) else { return nil }
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.timeZone = target
    formatter.calendar = calendar
    formatter.dateStyle = .full
    let day = formatter.string(from:date)
    formatter.dateStyle = .none
    formatter.timeStyle = .short
    let time = formatter.string(from:date)
    if !clock && words.contains("year") && words.isDisjoint(with:["day","month","date","weekday"]) {
      formatter.dateFormat = "yyyy"
      return "It’s " + formatter.string(from:date) + location + "."
    }
    if clock && !wantsDate { return "It’s " + time + location + "." }
    if clock { return "It’s " + day + ", " + time + location + "." }
    if !location.isEmpty { return "The date" + location + " is " + day + "." }
    switch offset {
    case 0: return "Today is " + day + "."
    case 1: return "Tomorrow is " + day + "."
    case -1: return "Yesterday was " + day + "."
    default: return day + "."
    }
  }

  private static func arithmetic(_ key:String) -> String? {
    let normalized = key.replacingOccurrences(of:"−",with:"-")
    guard let match = normalized.wholeMatch(of:#/(?:what is |whats |calculate |how much is )?(-?[0-9]{1,12}(?:\.[0-9]{1,8})?) *(\+|-|\*|×|x|/|÷|plus|minus|times|multiplied by|divided by|percent of|% of) *(-?[0-9]{1,12}(?:\.[0-9]{1,8})?)(?: equals|=)?/#),
      let a = Decimal(string:String(match.1)), let b = Decimal(string:String(match.3)) else { return nil }
    var value:Decimal
    switch match.2 {
    case "+","plus": value = a+b
    case "-","minus": value = a-b
    case "percent of","% of": value = a*b/100
    case "/","÷","divided by":
      guard b != 0 else { return "Division by zero is undefined." }
      value = a/b
    default: value = a*b
    }
    var rounded = Decimal()
    NSDecimalRound(&rounded,&value,10,.plain)
    return (rounded == value ? "" : "Approximately ") + NSDecimalNumber(decimal:rounded).stringValue
  }
}
