import Foundation

// The runtime and server arguments are fixed. Model text never reaches a process argument.
@MainActor final class LocalAnswers {
  static let shared = LocalAnswers()
  static let model = "gemma3:4b"
  static let binary = URL.applicationSupportDirectory
    .appending(path:"AXON.local/Runtime/ollama-0.40.25/ollama")
  private var server: Process?
  private var client: LocalJournalModel?
  private var idle: Task<Void,Never>?

  func stop() {
    idle?.cancel()
    if let server, server.isRunning { server.terminate() }
    server = nil
    client = nil
  }
  func answer(_ question: String, spoken:Bool = true, evidence:String? = nil, prior:String? = nil, retry:Bool = false) async throws -> String {
    let provider = try await ready()
    return try await provider.reason(question, model:Self.model, spoken:spoken, managed:true, evidence:evidence, prior:prior, retry:retry)
  }
  func ready() async throws -> LocalJournalModel {
    idle?.cancel()
    if server?.isRunning != true {
      let port = Int.random(in:49152...65535)
      let process = Process()
      process.executableURL = Self.binary
      process.arguments = ["serve"]
      var env = ProcessInfo.processInfo.environment
      env["OLLAMA_HOST"] = "127.0.0.1:\(port)"
      env["OLLAMA_NO_CLOUD"] = "1"
      env["OLLAMA_MAX_LOADED_MODELS"] = "1"
      env["OLLAMA_NUM_PARALLEL"] = "1"
      process.environment = env
      process.standardOutput = FileHandle.nullDevice
      process.standardError = FileHandle.nullDevice
      try process.run()
      server = process
      client = LocalJournalModel(port:port)
    }
    guard let process = server, let provider = client else { throw JournalProviderError.unavailable }
    defer {
      if server === process {
        idle = Task { [weak self] in
          do { try await Task.sleep(for:.seconds(300)); self?.stop() } catch {}
        }
      }
    }
    for _ in 0..<50 {
      try Task.checkCancellation()
      guard process.isRunning else { throw JournalProviderError.unavailable }
      if let models = try? await provider.models() {
        guard process.isRunning, models.contains(Self.model) else { throw JournalProviderError.unavailable }
        return provider
      }
      try await Task.sleep(for:.milliseconds(200))
    }
    throw JournalProviderError.unavailable
  }
}
