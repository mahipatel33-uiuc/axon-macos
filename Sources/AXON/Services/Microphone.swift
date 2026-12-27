import AVFoundation

// A separate instance lives on each serial input tap. Never modify the engine's buffer.
final class MicrophoneSignal: @unchecked Sendable {
  private var gain: Float = 1
  private var lastUpdate = -Double.infinity
  private(set) var level: Float = 0

  func meterDue() -> Bool {
    let now = ProcessInfo.processInfo.systemUptime
    guard now - lastUpdate >= 0.08 else { return false }
    lastUpdate = now
    return true
  }

  func prepare(_ input: AVAudioPCMBuffer, amplify: Bool) -> AVAudioPCMBuffer {
    let n = Int(input.frameLength)
    let channels = Int(input.format.channelCount)
    guard n > 0, channels > 0, let src = input.floatChannelData,
          !input.format.isInterleaved else { return input }
    var peak: Float = 0
    var energy: Float = 0
    for c in 0..<channels {
      var sum: Float = 0
      for i in 0..<n {
        let x = src[c][i]
        peak = max(peak, abs(x))
        sum += x*x
      }
      energy = max(energy, sum)
    }
    level = sqrt(energy / Float(n))
    guard amplify, level >= 0.0015, peak < 0.9 else { gain = 1; return input }
    let target = min(4, max(1, 0.035 / level))
    let weight = Float(1 - exp(-Double(n) / (input.format.sampleRate * 0.045)))
    gain = min(0.9 / peak, gain + (target - gain) * weight)
    guard gain > 1.01, let copy = AVAudioPCMBuffer(pcmFormat:input.format,frameCapacity:input.frameLength),
          let dst = copy.floatChannelData else { return input }
    copy.frameLength = input.frameLength
    for c in 0..<channels {
      for i in 0..<n { dst[c][i] = src[c][i] * gain }
    }
    level *= gain
    return copy
  }
}

struct InputHealth {
  private var lastBuffer: TimeInterval
  private var device: String?
  init(device: String?, now: TimeInterval) {
    self.device = device
    lastBuffer = now
  }
  mutating func received(at now: TimeInterval) { lastBuffer = now }
  func interrupted(running: Bool, device current: String?, now: TimeInterval) -> Bool {
    !running || current != device || now - lastBuffer > 3
  }
}
