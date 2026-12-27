import Foundation

// Only normalized spectral features, never microphone buffers or transcriptions.
struct WakeProfile: Codable {
  let version: Int
  let templates: [WakeWordDetector.Phrase]
  let sensitivity: Float
  let guided: Bool

  init(_ detector: WakeWordDetector, guided: Bool) {
    version = 1
    templates = detector.templates
    sensitivity = detector.sensitivity
    self.guided = guided
  }
  func restore() throws -> WakeWordDetector {
    guard version == 1, (0...1).contains(sensitivity), templates.count == 3,
          templates.allSatisfy({ phrase in
            (16...95).contains(phrase.count) && phrase.allSatisfy { frame in
              frame.count == 28 && frame.allSatisfy { $0.isFinite && (0...1.001).contains($0) }
            }
          }) else { throw CocoaError(.fileReadCorruptFile) }
    var detector = WakeWordDetector()
    detector.templates = templates
    detector.sensitivity = sensitivity
    return detector
  }
}

struct WakeStore {
  let directory: URL
  init(_ directory: URL = URL.applicationSupportDirectory.appending(path:"AXON.local/Voice")) {
    self.directory = directory
  }
  var url: URL { directory.appending(path:"wake-v1.plist") }
  func save(_ profile: WakeProfile) throws {
    _ = try profile.restore()
    let fm = FileManager.default
    try fm.createDirectory(at:directory,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
    try fm.setAttributes([.posixPermissions:0o700],ofItemAtPath:directory.path)
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    try encoder.encode(profile).write(to:url,options:.atomic)
    try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
    var file = url
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? file.setResourceValues(values)
  }
  func load() throws -> WakeProfile? {
    guard FileManager.default.fileExists(atPath:url.path) else { return nil }
    guard let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize, size <= 512000 else {
      throw CocoaError(.fileReadCorruptFile)
    }
    let profile = try PropertyListDecoder().decode(WakeProfile.self,from:Data(contentsOf:url))
    _ = try profile.restore()
    return profile
  }
  func forget() throws {
    if FileManager.default.fileExists(atPath:url.path) { try FileManager.default.removeItem(at:url) }
  }
}

struct WakeAvailability {
  var suspended = Set<String>()
  var active: Bool { suspended.isEmpty }
  mutating func update(_ reason:String, blocked:Bool) {
    if blocked { suspended.insert(reason) } else { suspended.remove(reason) }
  }
}
