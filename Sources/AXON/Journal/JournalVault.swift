import CommonCrypto
import CryptoKit
import Foundation
import Security

enum JournalFault: Error, LocalizedError {
  case locked, credential, weak, storage, conflict, readOnly, missing, denied, invalid
  var errorDescription: String? {
    switch self {
    case .credential:
      return "The password didn’t open this content, or the encrypted file is damaged."
    case .weak:
      return "Choose a password with at least 12 characters. A longer unique phrase is best."
    case .storage:
      return "Couldn’t save the change. Check available disk space and folder permissions."
    case .conflict: return "The notebook changed on disk. Lock and reopen before editing."
    case .readOnly: return "Turn off read-only before editing this page."
    case .missing: return "This page is unavailable."
    case .denied: return "Choose a page and explicitly allow this reflection."
    case .invalid: return "This file isn’t a supported AXON Journal backup."
    case .locked: return "Unlock your journal to continue."
    }
  }
}
struct JournalEnvelope: Codable {
  let version: Int
  let salt: Data
  let sealed: Data
  static func saltBytes() throws -> Data {
    var bytes = [UInt8](repeating: 0, count: 32)
    guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
      throw JournalFault.storage
    }
    return Data(bytes)
  }
  static func derive(_ password: String, salt: Data) throws -> SymmetricKey {
    guard salt.count == 32 else { throw JournalFault.invalid }
    var bytes = [UInt8](repeating: 0, count: 32)
    defer { _ = bytes.withUnsafeMutableBytes { $0.initializeMemory(as: UInt8.self, repeating: 0) } }
    let result = password.withCString { chars in
      salt.withUnsafeBytes { raw in
        CCKeyDerivationPBKDF(
          CCPBKDFAlgorithm(kCCPBKDF2), chars, password.utf8.count,
          raw.bindMemory(to: UInt8.self).baseAddress, salt.count,
          CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000, &bytes, 32)
      }
    }
    guard result == kCCSuccess else { throw JournalFault.storage }
    return SymmetricKey(data: bytes)
  }
  static func wrap<T: Encodable>(_ object: T, key: SymmetricKey, salt: Data, context: String) throws
    -> Self
  {
    let plain = try JSONEncoder().encode(object)
    let box = try AES.GCM.seal(plain, using: key, authenticating: Data(context.utf8))
    guard let combined = box.combined else { throw JournalFault.storage }
    return Self(version: 1, salt: salt, sealed: combined)
  }
  func open<T: Decodable>(_ type: T.Type, password: String, context: String) throws -> (
    T, SymmetricKey
  ) {
    guard version == 1 else { throw JournalFault.invalid }
    let key = try Self.derive(password, salt: salt)
    do {
      let plain = try AES.GCM.open(
        AES.GCM.SealedBox(combined: sealed), using: key, authenticating: Data(context.utf8))
      return (try JSONDecoder().decode(type, from: plain), key)
    } catch { throw JournalFault.credential }
  }
}
struct JournalVault {
  let url: URL
  static let context = "AXON.Journal.book.v1"
  var exists: Bool { FileManager.default.fileExists(atPath: url.path) }
  func load(password: String, source: URL? = nil) throws -> (Notebook, SymmetricKey, Data) {
    let data = try Data(contentsOf: source ?? url)
    guard let envelope = try? JSONDecoder().decode(JournalEnvelope.self, from: data) else {
      throw JournalFault.invalid
    }
    let (book, key) = try envelope.open(Notebook.self, password: password, context: Self.context)
    guard Set(book.pages.map(\.id)).count == book.pages.count,
      book.pages.allSatisfy({ record in
        switch record.value {
        case .plain(let entry): return record.id == entry.id
        case .protected: return true
        }
      })
    else { throw JournalFault.invalid }
    return (book, key, envelope.salt)
  }
  func save(_ book: Notebook, key: SymmetricKey, salt: Data) throws {
    do {
      let folder = url.deletingLastPathComponent()
      try FileManager.default.createDirectory(
        at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
      let envelope = try JournalEnvelope.wrap(book, key: key, salt: salt, context: Self.context)
      try JSONEncoder().encode(envelope).write(to: url, options: .atomic)
      try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    } catch { throw JournalFault.storage }
  }
}
