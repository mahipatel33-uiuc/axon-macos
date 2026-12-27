import Foundation

@MainActor extension JournalSession {
  func generateReflection(_ id:UUID,mode:ReflectionMode,authorized:Bool,provider:any ReflectionProvider,
                          cloudApproval:URL?=nil,dialogue:String="") throws {
    guard authorized,reflectionEnabled,!processing,screen == .reflection(id),let page=entry(id) else {throw JournalFault.denied}
    if let transport=provider as? ReflectionTransport, transport.endpoint != cloudApproval {throw JournalFault.denied}
    guard !page.body.trim.isEmpty else {throw ReflectionIssue.empty}
    let safeCheck=JournalIntelligence.reflect(JournalEntry(body:page.body+"\n"+dialogue),mode:mode)
    if safeCheck.safety {draftReflection=nil;showSupport(id,safeCheck);return}
    let ticket=UUID(), version=revision, session=epoch
    requestID=ticket;processing=true;warning="";touch()
    let excerpt=String(page.body.prefix(ReflectionEngine.limit))
    requestTask=Task { [weak self] in
      guard let self,self.requestID==ticket,self.epoch==session,self.screen == .reflection(id),
            self.entry(id)?.body==page.body,self.reflectionEnabled else{return}
      defer {
        if self.requestID==ticket {self.processing=false;self.requestTask=nil;self.requestID=nil}
      }
      do {
        try Task.checkCancellation()
        let data=try await provider.generate(mode:mode,body:excerpt,dialogue:dialogue)
        try Task.checkCancellation()
        guard self.requestID==ticket,self.screen == .reflection(id),self.reflectionEnabled,
              self.epoch==session,self.entry(id) != nil else{return}
        guard version==self.revision else{throw ReflectionIssue.changed}
        let fields=try ReflectionEngine.validate(data,mode:mode)
        self.draftReflection=ReflectionNote(mode:mode,source:provider.label,date:Date(),fields:fields,dialogue:dialogue)
      } catch {
        guard self.requestID==ticket,!Task.isCancelled else{return}
        self.warning=((error as? ReflectionIssue) ?? .unavailable).localizedDescription
      }
    }
  }
  func saveNote(_ id:UUID) throws {
    guard screen == .reflection(id),!processing,let note=draftReflection,entry(id) != nil else{throw JournalFault.denied}
    try change(id) { page in
      var saved=page.reflections ?? []
      if !saved.contains(where:{$0.id==note.id}) {saved.append(note)}
      page.reflections=saved
    }
    draftReflection=nil
    returnFromInsert()
  }
  func transfer(_ id:UUID,option:String,action:ReflectionAction,confirmed:Bool) throws {
    guard confirmed,screen == .reflection(id),entry(id) != nil,!processing,
      let note=draftReflection,note.mode == .suggest,
      note.mode.labels.dropFirst().contains(where:{note.fields[$0]?.trim==option}),let offerAction else {throw JournalFault.denied}
    offerAction(action,action == .plan ? "" : option)
  }
  func patterns(_ id:UUID,other:UUID,approved:Bool) throws -> [String] {
    guard approved,screen == .reflection(id),id != other,let a=entry(id),let b=entry(other),!protected(other) else {throw JournalFault.denied}
    let common=Set(SemanticSearchService.words(a.body)).intersection(SemanticSearchService.words(b.body))
    return Array(common.filter{$0.count>=5}.sorted().prefix(12))
  }
}
