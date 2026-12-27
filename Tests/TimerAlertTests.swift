import AppKit
import Testing
@testable import AXON

@MainActor @Test func timerSoundsAndRepeat() async throws {
  for name in TimerAlert.choices {
    let clip = try #require(NSSound(contentsOf:TimerAlert.resource(name),byReference:false))
    #expect(clip.duration > 0 && clip.duration < 1.9)
  }
  let id = UUID().uuidString
  let prefs = UserDefaults(suiteName:id)!
  defer { prefs.removePersistentDomain(forName:id) }
  var volumes:[Float] = []
  let alert = TimerAlert(defaults:prefs) { name,volume in
    #expect(name == "Glass")
    volumes.append(volume)
  }
  alert.ring()
  #expect(alert.ringing)
  let cancelled = alert.repeatTask
  alert.stop()
  await cancelled?.value
  #expect(!alert.ringing && volumes.count == 1)
  volumes.removeAll()
  alert.ring()
  await alert.repeatTask?.value
  #expect(volumes.count == 5)
  #expect(!alert.ringing)
  #expect(volumes.last! < volumes.first!)
  prefs.set(true,forKey:"timerSilent")
  alert.ring()
  #expect(volumes.count == 5)
  prefs.set(false,forKey:"timerSilent")
  prefs.set(true,forKey:"timerSingle")
  alert.ring()
  await alert.repeatTask?.value
  #expect(volumes.count == 6)
}
