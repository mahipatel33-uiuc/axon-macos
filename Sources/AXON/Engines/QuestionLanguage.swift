import Foundation

enum QuestionLanguage {
  static func clean(_ text:String) -> String {
    text.trim.replacingOccurrences(of:"’",with:"'")
      .replacingOccurrences(of:#"(?i)^(?:hey axon[, ]+)?(?:please )?(?:(?:can|could|would) you (?:please )?(?:tell me )?)?(?=(?:what|why|where|who|when|how|explain|define|describe|compare)\b)"#,with:"",options:.regularExpression)
      .replacingOccurrences(of:#"(?i)^whats\b|^what's\b"#,with:"What is",options:.regularExpression)
      .replacingOccurrences(of:#"(?i)^(what is|define|explain|describe) a (?=a[ct]|e[ln]|i[dm]|o[rs])"#,with:"$1 an ",options:.regularExpression)
  }

  static func definition(_ text:String) -> String? {
    let key = clean(text).lowercased().trimmingCharacters(in:CharacterSet(charactersIn:"?!. "))
    guard let match = key.wholeMatch(of:#/(?:what is|what are|define|explain|describe|tell me about|give me a definition of) (?:an? |the )?([\p{L}][\p{L} -]{1,74})/#) else { return nil }
    return String(match.1).trim
  }

  static func followUp(_ text:String) -> Bool {
    let key = text.lowercased().trimmingCharacters(in:.punctuationCharacters.union(.whitespaces))
    return ["why","how","how so","tell me more","go on","give me an example","say it again","explain again","simplify that","explain further"].contains(key)
      || key.range(of:#"\b(that|it|they|those|this|them|its|their)\b"#,options:.regularExpression) != nil && key.split(separator:" ").count <= 9
  }

  // Short offline study definitions. Longer questions still go to the general model.
  static func studyAnswer(_ text:String) -> String? {
    guard let term = definition(text) else {return nil}
    switch term {
    case "action potential","action potentials":
      return "An action potential is a brief electrical signal that travels along a nerve or muscle cell. In a typical neuron, sodium ions rush in and raise the voltage, then potassium ions flow out and bring it back down."
    case "neuron","neurons": return "A neuron is a nerve cell that receives and sends information using electrical signals and chemical messengers."
    case "axon" where text.lowercased().contains("an axon"), "axons":
      return "An axon is the part of a neuron that carries electrical signals away from the cell body toward other cells."
    case "synapse","synapses": return "A synapse is a junction where a neuron passes a signal to another cell, usually by releasing a chemical messenger across a tiny gap."
    case "depolarization","depolarisation": return "Depolarization happens when the voltage inside a cell becomes less negative relative to the outside. In a typical neuron, sodium ions entering the cell cause the rising phase of an action potential."
    case "repolarization","repolarisation": return "Repolarization is the return of a cell’s membrane voltage toward its resting value after depolarization. In many neurons, potassium ions moving out help drive this change."
    case "resting potential","resting membrane potential": return "The resting membrane potential is the voltage difference across a cell’s membrane when it is at rest. In many neurons the inside is about 70 millivolts more negative than the outside."
    case "osmosis": return "Osmosis is the net movement of water through a selectively permeable membrane toward lower water potential. At equal pressure, water tends to move toward the side with more dissolved particles that cannot cross."
    case "diffusion": return "Diffusion is the net spread of particles from regions of higher concentration to lower concentration through random motion."
    case "photosynthesis": return "Photosynthesis uses light energy to make energy-rich compounds. Plants use carbon dioxide and water to make sugars and release oxygen."
    default: return nil
    }
  }
}

// Numeric expressions only. Terms bind tighter than sums. No expression evaluator.
struct SpokenCalculation {
  private var input:Substring
  private var zeroDivision = false
  init(_ text:String) {
    var s = text.replacingOccurrences(of:#"^(what is |whats |calculate |how much is )"#,with:"",options:.regularExpression)
    for (word,op) in [("multiplied by","*"),("divided by","/"),("times","*"),("plus","+"),("minus","-"),("×","*"),("÷","/"),("−","-")] {
      s = s.replacingOccurrences(of:word,with:op)
    }
    input = s[...]
  }
  private mutating func take(_ c:Character) -> Bool {
    while input.first == " " {input.removeFirst()}
    guard input.first == c else {return false}
    input.removeFirst()
    return true
  }
  private mutating func factor() -> Decimal? {
    let sign:Decimal = take("-") ? -1 : 1
    if take("(") {
      guard let n = sum(),take(")") else {return nil}
      return sign*n
    }
    guard let match = input.prefixMatch(of:#/[0-9]{1,12}(?:\.[0-9]{1,8})?/#),
          let n = Decimal(string:String(match.output),locale:Locale(identifier:"en_US_POSIX")) else{return nil}
    input = input[match.range.upperBound...]
    return sign*n
  }
  private mutating func product() -> Decimal? {
    guard var n = factor() else{return nil}
    while true {
      let multiply = take("*")
      guard multiply || take("/") else {return n}
      guard let right = factor() else{return nil}
      if !multiply && right == 0 {zeroDivision=true;continue}
      n = multiply ? n*right : n/right
      guard !n.isNaN else{return nil}
    }
  }
  private mutating func sum() -> Decimal? {
    guard var n = product() else{return nil}
    while true {
      let add = take("+")
      guard add || take("-") else{return n}
      guard let right = product() else{return nil}
      n = add ? n+right : n-right
      guard !n.isNaN else{return nil}
    }
  }
  mutating func answer() -> String? {
    guard input.count <= 150, input.filter({"+-*/".contains($0)}).count >= 2,
          input.allSatisfy({"0123456789. +-*/()".contains($0)}),
          var n = sum(),input.isEmpty else {return nil}
    if zeroDivision {return "Division by zero is undefined."}
    var rounded = Decimal()
    NSDecimalRound(&rounded,&n,10,.plain)
    return (rounded == n ? "" : "Approximately ") + NSDecimalNumber(decimal:rounded).stringValue
  }
}
