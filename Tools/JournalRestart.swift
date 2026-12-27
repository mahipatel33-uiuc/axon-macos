import Foundation

@main @MainActor struct JournalRestart {
  static func main() throws {
    let directory = URL(fileURLWithPath: CommandLine.arguments[2])
    let book = JournalSession(directory: directory)
    let pass = "cross process journal fixture"
    let page = "cross process page fixture"
    if CommandLine.arguments[1] == "write" {
      try book.create(pass)
      try book.change(book.currentID!) { $0.body = "Visible writing" }
      let other = try book.add()
      try book.change(other) {
        $0.body = "Private writing"
        $0.title = "Hidden title"
      }
      try book.protect(other, password: page)
      return
    }
    precondition(!book.unlocked && book.available().isEmpty)
    try book.unlock(pass)
    precondition(book.available().count == 1 && book.available()[0].body == "Visible writing")
    let id = book.id(at: 1)!
    precondition(book.entry(id) == nil)
    try book.reveal(id, password: page)
    precondition(book.entry(id)?.title == "Hidden title" && book.available("Private").isEmpty)
    let output = String(decoding: try book.exportData(), as: UTF8.self)
    precondition(!output.contains("Hidden title") && !output.contains("Private writing"))
    try book.eraseJournal(password: pass)
    print("Journal cross-process checks passed")
  }
}
