import AVFoundation
import Foundation

@main struct WakeCheck {
  static func sample(_ phrase:String,_ rate:Float, noise:Float = 0) async -> WakeWordDetector.Phrase? {
    let speaker = AVSpeechSynthesizer()
    let utterance = AVSpeechUtterance(string:phrase)
    utterance.voice = AVSpeechSynthesisVoice(language:"en-US")
    utterance.rate = rate
    var detector = WakeWordDetector()
    var longest = WakeWordDetector.Phrase()
    var seed:UInt32 = 7123
    let stream = AsyncStream<([Float],Int)> { continuation in
      speaker.write(utterance) { audio in
        guard let pcm = audio as? AVAudioPCMBuffer, pcm.frameLength > 0 else { continuation.finish(); return }
        let n = Int(pcm.frameLength)
        let samples:[Float]
        if let channel = pcm.floatChannelData?[0] {
          samples = Array(UnsafeBufferPointer(start:channel,count:n))
        } else if let channel = pcm.int16ChannelData?[0] {
          samples = (0..<n).map { Float(channel[$0])/32768 }
        } else { continuation.finish(); return }
        continuation.yield((samples,Int(pcm.format.sampleRate)))
      }
    }
    var sampleRate = 0
    for await (chunk,hz) in stream {
      sampleRate = hz
      var samples = chunk
      for i in samples.indices {
        seed = seed &* 1664525 &+ 1013904223
        samples[i] += noise * (Float(seed)/Float(UInt32.max)*2 - 1)
      }
      for i in stride(from:0,to:samples.count,by:512) {
        let block = Array(samples[i..<min(samples.count,i+512)])
        if let candidate = detector.consume(block,rate:hz), candidate.count > longest.count {
          longest = candidate
        }
      }
    }
    if sampleRate == 0 { print("No PCM output") }
    if let tail = detector.consume(Array(repeating:0,count:sampleRate/2),rate:sampleRate), tail.count > longest.count {
      longest = tail
    }
    withExtendedLifetime(speaker) {}
    return longest.isEmpty ? nil : longest
  }
  static func main() async {
    var detector = WakeWordDetector()
    for speed:Float in [0.48,0.50,0.52] {
      guard let reference = await sample("Hey Axon",speed) else { print("No usable synthesized reference"); exit(1) }
      print("Template frames",reference.count)
      detector.templates.append(reference)
    }
    func ending(_ phrase:WakeWordDetector.Phrase) -> Float {
      detector.templates.map { WakeWordDetector.distance(Array(phrase.suffix(5)),Array($0.suffix(5))) }.sorted()[1]
    }
    for rate:Float in [0.41,0.44,0.46,0.53,0.55,0.58] {
      if let other = await sample("Hey Axon",rate) {
        print("Speed",rate,other.count,ending(other),detector.templates.map { WakeWordDetector.distance(other,$0) }.sorted()[1],detector.matches(other))
      }
    }
    for phrase in ["Hey Axon","Hey Jackson","Hey Max","Hey Alex","Hey Axel","Hey Siri","Open Safari","Plan my day","Today is sunny"] {
      for noise:Float in [0,0.003] {
        let result = await sample(phrase,0.49,noise:noise)
        print(phrase,noise,result.map(ending) ?? 1,result.map { candidate in detector.templates.map { WakeWordDetector.distance(candidate,$0) }.sorted()[1] } ?? 1,result.map { detector.matches($0) ? "match":"rejected" } ?? "no segment")
      }
    }
  }
}
