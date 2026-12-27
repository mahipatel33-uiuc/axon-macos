import Foundation

// Short-lived spectral templates. No speech recognizer, files or network in this path.
struct WakeWordDetector {
  typealias Phrase = [[Float]]
  var templates = [Phrase]()
  var sensitivity:Float = 0.45
  private var pending = [Float]()
  private var frames = Phrase()
  private var quiet = 0
  private var noise:Float = 0.001
  private var overflow = false
  private var coefficients = [Float]()
  private var window = [Float]()
  private var sampleRate = 0

  mutating func consume(_ samples:[Float],rate:Int) -> Phrase? {
    guard (8000...192000).contains(rate) else { return nil }
    let count = rate / 50
    if sampleRate != rate {
      sampleRate = rate
      coefficients = (0..<28).map { i in
        let frequency = 160 * pow(1.12,Double(i))
        return Float(2 * cos(2 * Double.pi * frequency / Double(rate)))
      }
      window = (0..<count).map { Float(0.5 - 0.5*cos(2 * Double.pi * Double($0)/Double(count))) }
      pending = []; frames = []; quiet = 0; overflow = false
    }
    pending += samples
    while pending.count >= count {
      let chunk = Array(pending.prefix(count))
      pending.removeFirst(count)
      let rms = sqrt(chunk.reduce(Float.zero){$0+$1*$1}/Float(count))
      if rms < max(0.0018,noise*3) {
        if frames.isEmpty { noise = 0.96*noise + 0.04*rms }
        quiet += 1
        if quiet >= 14 {
          let phrase = frames
          frames = []; quiet = 0
          let valid = !overflow && phrase.count >= 16
          overflow = false
          if valid { return phrase }
        }
        continue
      }
      quiet = 0
      if frames.count >= 95 {
        // Recover if persistent room noise was mistaken for one long phrase.
        overflow = true
        noise = 0.96*noise + 0.04*min(rms,0.04)
        continue
      }
      let input = zip(window,chunk).map(*)
      var bands = coefficients.map { k -> Float in
        var a:Float = 0, b:Float = 0
        for x in input { let v = x + k*a - b; b = a; a = v }
        return log1p(max(0,a*a + b*b - k*a*b) / (rms*rms*Float(count)))
      }
      let norm = max(0.0001,sqrt(bands.reduce(Float.zero){$0+$1*$1}))
      for i in bands.indices { bands[i] /= norm }
      frames.append(bands)
    }
    return nil
  }

  static func distance(_ lhs:Phrase,_ rhs:Phrase) -> Float {
    guard !lhs.isEmpty, !rhs.isEmpty, max(lhs.count,rhs.count)*10 <= min(lhs.count,rhs.count)*16 else { return 1 }
    var previous = Array(repeating:Float.infinity,count:rhs.count+1)
    previous[0] = 0
    for x in lhs {
      var row = Array(repeating:Float.infinity,count:rhs.count+1)
      for (i,y) in rhs.enumerated() {
        let similarity = zip(x,y).reduce(Float.zero){$0+$1.0*$1.1}
        row[i+1] = max(0,1-similarity) + min(previous[i],min(previous[i+1],row[i])+0.035)
      }
      previous = row
    }
    return previous.last! / Float(max(lhs.count,rhs.count))
  }
  func matches(_ phrase:Phrase) -> Bool {
    guard templates.count == 3 else { return false }
    // A shared onset can dominate the average. Check the final 100 ms separately.
    let limit = 0.035 + 0.12 * min(1,max(0,sensitivity))
    let ending = Array(phrase.suffix(5))
    return templates.filter { sample in
      Self.distance(phrase,sample) < limit
        && Self.distance(ending,Array(sample.suffix(5))) < limit
    }.count >= 2
  }
}
