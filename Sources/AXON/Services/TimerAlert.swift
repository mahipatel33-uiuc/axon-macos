import AppKit

@MainActor final class TimerAlert: ObservableObject {
  @Published private(set) var ringing = false
  static let choices = ["Glass", "Bottle", "Blow", "Pop"]
  private let defaults: UserDefaults
  private(set) var repeatTask: Task<Void,Never>?
  private var sound: NSSound?
  private let testOutput: ((String,Float) -> Void)?

  init(defaults:UserDefaults = .standard, output: ((String,Float) -> Void)? = nil) {
    self.defaults = defaults
    self.testOutput = output
  }
  static func resource(_ name:String) -> URL {
    let selection = choices.contains(name) ? name : choices[0]
    return URL(fileURLWithPath:"/System/Library/Sounds").appendingPathComponent(selection+".aiff")
  }
  func stop() {
    ringing = false
    repeatTask?.cancel()
    repeatTask = nil
    sound?.stop()
    sound = nil
  }
  private func play(_ name:String,_ volume:Float) {
    if let testOutput { testOutput(name,volume); return }
    guard let clip = NSSound(contentsOf:Self.resource(name),byReference:false) else { return }
    clip.volume = volume
    clip.loops = false
    sound = clip
    clip.play()
  }
  func ring() {
    stop()
    let volume = min(1,max(0,(defaults.object(forKey:"timerVolume") as? NSNumber)?.floatValue ?? 0.55))
    guard !defaults.bool(forKey:"timerSilent"),volume > 0 else { return }
    let name = defaults.string(forKey:"timerTone") ?? Self.choices[0]
    play(name,volume)
    if defaults.bool(forKey:"timerSingle") { return }
    ringing = true
    repeatTask = Task { [weak self] in
      for step in 1...5 {
        let next = ContinuousClock.now + .seconds(2)
        do { try await Task.sleep(until:next,clock:.continuous) } catch { return }
        guard let self, !Task.isCancelled else { return }
        guard step < 5, ContinuousClock.now < next + .seconds(15), !self.defaults.bool(forKey:"timerSilent"),
              !self.defaults.bool(forKey:"timerSingle") else {
          self.ringing = false
          return
        }
        self.play(name,volume * (1 - Float(step) * 0.08))
      }
    }
  }
}
