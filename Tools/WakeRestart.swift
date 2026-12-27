import Foundation

@main struct WakeRestart {
  static func main() throws {
    let args = CommandLine.arguments
    guard args.count == 3, args[2].hasPrefix(".build/wake-check.") else { exit(2) }
    let store = WakeStore(URL(fileURLWithPath:args[2]))
    var frame = Array(repeating:Float(0),count:28)
    frame[6] = 1
    let sample = Array(repeating:frame,count:44)
    switch args[1] {
    case "write":
      var detector = WakeWordDetector()
      detector.templates = [sample,sample,sample]
      try store.save(WakeProfile(detector,guided:true))
    case "reload":
      guard let saved = try store.load(),saved.guided,try saved.restore().matches(sample) else { exit(3) }
      try store.forget()
    case "verify":
      guard try store.load() == nil else { exit(4) }
      print("Cross-process template save, restore, match and deletion passed")
    default: exit(2)
    }
  }
}
