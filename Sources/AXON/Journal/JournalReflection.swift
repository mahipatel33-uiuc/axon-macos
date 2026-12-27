import SwiftUI

struct ReflectionChoice: View {
  @ObservedObject var j: JournalSession
  let id: UUID
  @State private var mode:ReflectionMode = .vent
  @State private var permission=false
  @State private var cloud=false
  @State private var endpoint=""
  @State private var model=""
  @State private var key=""
  @State private var reply=""
  @State private var other=0
  @State private var comparison:[String]?
  @State private var question=0
  @State private var more=false
  private var allowed:Bool { !j.protected(id) || permission }
  private var writing:String { j.entry(id)?.body ?? "" }
  private func confirm(_ title:String,_ text:String,_ button:String) -> Bool {
    let alert=NSAlert()
    alert.messageText=title
    alert.informativeText=text
    alert.addButton(withTitle:"Cancel")
    alert.addButton(withTitle:button)
    return alert.runModal() == .alertSecondButtonReturn && j.screen == .reflection(id) && j.entry(id) != nil
  }
  private func generate(_ dialogue:String="") {
    let excerpt=String(writing.prefix(ReflectionEngine.limit))
    var transport=ReflectionTransport()
    if cloud {
      guard let url=ReflectionTransport.validURL(endpoint),!model.trim.isEmpty else {
        j.warning="Enter an HTTPS chat completions URL and model name.";return
      }
      guard confirm("Send this request to \(url.host ?? "")?",
        "\(url.absoluteString)\nModel: \(model)\nMode: \(mode.rawValue)\nThe service receives reflection instructions, the first \(excerpt.count) characters on page \(j.pageNumber(id)) and \(dialogue.suffix(1400).count) characters of reflection dialogue including any reply. It may retain them or charge you.","Send once"),
        excerpt==String(writing.prefix(ReflectionEngine.limit)) else{return}
      transport=ReflectionTransport(endpoint:url,model:model.trim,key:key)
      key=""
    }
    j.attempt {try j.generateReflection(id,mode:mode,authorized:allowed,provider:transport,cloudApproval:transport.endpoint,dialogue:dialogue)}
    if j.processing { permission=false }
  }
  var body:some View {
    PaperPanel(title:"A moment to reflect") {
      if !j.processing && j.draftReflection == nil {
        Text("What would feel useful right now?").font(JInk.hand(21))
        Picker("Approach",selection:$mode) {
          ForEach(ReflectionMode.allCases,id:\.self){Text($0.rawValue).tag($0)}
        }.pickerStyle(.radioGroup).labelsHidden().onChange(of:mode){permission=false}
      }
      if j.draftReflection != nil {
        DisclosureGroup("Your writing · page \(j.pageNumber(id))") { Text(writing).font(JInk.serif(18)) }
      }
      if j.processing {
        HStack {
          ProgressView().controlSize(.small)
          Text(cloud ? "Reflecting with the selected provider…" : "Reflecting on this Mac…").font(JInk.hand(18))
          Button("Cancel generation"){j.cancelModel()}
        }
      } else {
        controls
        if let note=j.draftReflection {
          annotation(note)
        } else {
          if j.reflectionEnabled {
            Button("Reflect with AXON"){generate()}.buttonStyle(JournalButton()).disabled(!allowed || writing.trim.isEmpty)
          }
          HStack {
            Button(mode == .vent ? "Keep writing in silence" : "Go back"){ j.returnFromInsert() }
            Button("Use text prompts"){j.attempt{try j.reflect(id,mode:mode,authorized:allowed)}}.disabled(!allowed)
          }
          Text("Text prompts use rules on this page. AXON can make mistakes and cannot provide professional care or monitor safety.").font(.caption)
          mapping
          if j.reflectionEnabled && !cloud {
            JournalModelChoice(j:j,id:id,mode:mode,allowed:allowed).id(mode)
          }
        }
      }
    }.onAppear{if let note=j.draftReflection {mode=note.mode}}
      .onChange(of:j.draftReflection?.id){reply="";question=0;more=false}
      .onChange(of:j.reflectionEnabled){if !j.reflectionEnabled {cloud=false;key="";reply=""}}
  }
  @ViewBuilder var controls:some View {
    Toggle("Enable AI reflections",isOn:$j.reflectionEnabled)
    if j.reflectionEnabled {
      Picker("Processing",selection:$cloud) {
        Text("On this Mac").tag(false)
        Text("External provider").tag(true)
      }.pickerStyle(.segmented).onChange(of:cloud){key="";permission=false}
      if cloud {
        TextField("HTTPS chat completions URL",text:$endpoint)
        TextField("Provider model name",text:$model)
        SecureField("API key for this request only",text:$key)
        DisclosureGroup("Review page excerpt"){Text(String(writing.prefix(ReflectionEngine.limit)))}
        Text("External processing · Review the destination and text before every send. Your provider may retain data or charge fees. Cancel cannot recall a sent request.")
      } else {
        Label("On this Mac · Gemma 3 via local Ollama",systemImage:"lock.shield")
        if !FileManager.default.isExecutableFile(atPath:LocalAnswers.binary.path) {Text("Install AXON’s local Ollama runtime and Gemma 3 4B before generating.")}
      }
      Text(writing.trim.isEmpty ? "Write something on the page first." : "Generating authorizes this page’s first \(min(writing.count,4000)) characters and up to 1,400 characters of this reflection’s dialogue. No other pages.").font(.caption).foregroundStyle(JInk.secondary)
    }
    if j.protected(id) { Toggle("Allow this private page once",isOn:$permission) }
  }
  func annotation(_ note:ReflectionNote) -> some View {
    VStack(alignment:.leading,spacing:14) {
      Divider()
      Text(note.mode.rawValue).font(JInk.serif(25))
      Text(note.source+" · Review before saving").foregroundStyle(JInk.secondary)
      sections(note)
      details(note)
      options(note)
    }
  }
  @ViewBuilder func sections(_ note:ReflectionNote) -> some View {
      ForEach(note.mode.labels.indices,id:\.self){ i in
        let label=note.mode.labels[i]
        if let text=note.fields[label]?.trim.nonEmpty, note.mode != .questions || i == 0 || more {
          Text(label).font(JInk.hand(18)).foregroundStyle(JInk.pen)
          Text(text).font(JInk.serif(19)).lineSpacing(4).textSelection(.enabled)
          if note.mode == .suggest && i>0 {
            Menu("Use this option…") {
              ForEach(ReflectionAction.allCases,id:\.self){ action in
                Button(action.rawValue){
                  let details = action == .plan ? "Close Journal and open a plan preview without sharing text? No schedule changes until approval." : "Close Journal and copy only this option outside the encrypted notebook into a draft? Unsaved reflections will close. Review the draft before saving.\n\n"+text
                  if confirm(action.rawValue,details,"Continue") {
                    j.attempt{try j.transfer(id,option:text,action:action,confirmed:true)}
                  }
                }
              }
            }.disabled(j.offerAction == nil)
          }
        }
      }
  }
  @ViewBuilder func details(_ note:ReflectionNote) -> some View {
      if mode == .questions {
        Button(more ? "Show one question" : "Show more questions"){more.toggle();question=0}
        if more {
          Picker("Answer",selection:$question){ForEach(0..<mode.labels.count,id:\.self){i in Text(mode.labels[i]).tag(i)}}
        }
      }
      DisclosureGroup("Reflection Insights") {
        ForEach(["Observation","Possible meaning"],id:\.self){name in
          if let value=note.fields[name]?.trim.nonEmpty {
            Text(name=="Observation" ? "From your writing" : "Possible interpretation").bold()
            Text(value)
          }
        }
      }
      if !note.dialogue.isEmpty {DisclosureGroup("Earlier replies"){Text(note.dialogue)}}
      TextField("Write a reply here…",text:$reply,axis:.vertical).lineLimit(2...6).textFieldStyle(.roundedBorder)
      Text("Continuing replaces this draft. Save first to keep the current version.").font(.caption)
  }
  func dialogue(_ note:ReflectionNote)->String {
    let prompt=note.fields[mode.labels[question]] ?? ""
    return [note.dialogue,"AXON: "+prompt,"Writer: "+reply].joined(separator:"\n")
  }
  func options(_ note:ReflectionNote) -> some View {
      TaskFlow {
        Button("Continue reflecting"){
          generate(String((dialogue(note)).suffix(1400)))
        }.disabled(!allowed || reply.trim.isEmpty)
        Button("Regenerate"){generate(note.dialogue)}.disabled(!allowed)
        Button("Change mode"){j.draftReflection=nil;permission=false}
        Button("Save reflection"){
          j.attempt {
            if !reply.trim.isEmpty {
              j.draftReflection?.dialogue=dialogue(note)
            }
            try j.saveNote(id)
          }
        }.disabled(j.entry(id)?.readOnly != false)
        Button("Dismiss"){j.draftReflection=nil;j.returnFromInsert()}
      }
  }
  func evidence(_ page:JournalEntry,terms:[String])->some View {
    let examples=JournalLanguage.statements(page.body).filter {
      !Set(SemanticSearchService.words($0)).isDisjoint(with:terms)
    }.prefix(2)
    return VStack(alignment:.leading) {
      Text("Page "+String(j.pageNumber(page.id))+" · "+page.created.formatted(date:.abbreviated,time:.omitted)).bold()
      Text(examples.joined(separator:" … "))
    }
  }
  var mapping:some View {
    DisclosureGroup("Thought patterns · compare two pages") {
      VStack(alignment:.leading,spacing:10) {
        Text("Compare shared terms locally with AXON’s mapping tools. This creates no saved graph or model request.")
        Picker("Compare with",selection:$other) {
          Text("Choose a page").tag(0)
          ForEach(0..<j.count,id:\.self){ i in
            if let key=j.id(at:i),key != id,!j.protected(key){Text("Page \(i+1)").tag(i+1)}
          }
        }.onChange(of:other){comparison=nil}
        Button("Allow one comparison"){
          guard let key=j.id(at:other-1),confirm("Compare pages \(j.pageNumber(id)) and \(other)?","Only their writing is checked for repeated words.","Compare once") else{return}
          j.attempt{comparison=try j.patterns(id,other:key,approved:true)}
        }.disabled(other==0)
        if let words=comparison {
          Text("Pages \(j.pageNumber(id)) and \(other) · "+(words.isEmpty ? "No shared terms found." : words.joined(separator:", ")))
          if let key=j.id(at:other-1),let a=j.entry(id),let b=j.entry(key),!words.isEmpty {
            evidence(a,terms:words)
            evidence(b,terms:words)
          }
          Text("Repetition alone does not establish a pattern.").font(.caption)
          Button("Clear comparison"){comparison=nil}
        }
      }
    }
  }
}
struct InsertView: View {
  @ObservedObject var j: JournalSession
  let facing: Bool
  var body: some View {
    if let insert = j.insert {
      VStack(spacing: 12) {
        Text(insert.title).font(JInk.serif(31))
        Text(
          insert.safety
            ? "A safety reminder, based on words on this page."
            : "Local prompts and possible interpretations. Your original entry is unchanged."
        ).font(.callout)
        Spread(facing: facing && !insert.safety) {
          column(0, insert)
        } right: {
          column(1, insert)
        }
        HStack {
          if !insert.safety {
            Button("Add annotation") { j.insert?.sections.append(Annotation("My note", "")) }
          }
          Spacer()
          Text("Temporary insert").foregroundStyle(JInk.secondary)
          Button("Finish and discard") { j.returnFromInsert() }.buttonStyle(JournalButton())
        }.padding(.top, 16)
      }.padding(26)
    }
  }
  func binding(_ id: UUID, _ path: WritableKeyPath<Annotation, String>) -> Binding<String> {
    Binding(
      get: { j.insert?.sections.first { $0.id == id }?[keyPath: path] ?? "" },
      set: { v in
        if let i = j.insert?.sections.firstIndex(where: { $0.id == id }) {
          j.insert?.sections[i][keyPath: path] = v
        }
      })
  }
  func column(_ side: Int, _ insert: ReflectionInsert) -> some View {
    let sections = insert.sections
    let split = (sections.count + 1) / 2
    return ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        ForEach(Array(sections.enumerated()), id: \.element.id) { i, row in
          if !facing || insert.safety || (side == 0 ? i < split : i >= split) {
            if insert.safety {
              Text(row.heading).font(JInk.serif(23))
              Text(row.text).font(.body).textSelection(.enabled)
            } else {
              HStack {
                TextField("Heading", text: binding(row.id, \.heading)).font(JInk.hand(19))
                  .foregroundStyle(JInk.pen)
                JIcon("arrow.up", "Move earlier") { j.insert?.sections.swapAt(i, i - 1) }.disabled(
                  i == 0)
                JIcon("arrow.down", "Move later") { j.insert?.sections.swapAt(i, i + 1) }.disabled(
                  i + 1 >= sections.count)
                JIcon("xmark", "Reject annotation") {
                  j.insert?.sections.removeAll { $0.id == row.id }
                }
              }
              TextField("Add your words", text: binding(row.id, \.text), axis: .vertical).font(
                JInk.serif(20)
              ).lineSpacing(5)
            }
            Divider()
          }
        }
      }.textFieldStyle(.plain).padding(28).frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
struct ReplayView: View {
  @ObservedObject var j: JournalSession
  let facing: Bool
  @State private var query = ""
  @State private var earlier: UUID?
  @State private var later: UUID?
  var body: some View {
    let replay = EvolutionReplay(j.available(query))
    let list = replay.timeline
    let left = list.first { $0.id == earlier } ?? list.first
    let right = list.first { $0.id == later } ?? list.last
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("Evolution replay").font(JInk.serif(28))
        Spacer()
        TextField("Filter by topic", text: $query).textFieldStyle(.roundedBorder).frame(
          maxWidth: 240)
      }
      Text("Only your recorded words and moods. Private pages are excluded.").font(.callout)
      ScrollView(.horizontal, showsIndicators: false) {
        HStack {
          ForEach(replay.themes.prefix(10), id: \.self) { t in
            Button(t) { query = t }.buttonStyle(JournalButton(filled: false))
          }
        }
      }
      if list.isEmpty {
        Text("No matching entries.").padding()
        Spacer()
      } else {
        ScrollView(.horizontal) {
          HStack(spacing: 13) {
            ForEach(list) { moment in
              Button {
                if earlier == nil || later != nil {
                  earlier = moment.id
                  later = nil
                } else {
                  later = moment.id
                }
              } label: {
                VStack {
                  Circle().fill(
                    moment.id == left?.id || moment.id == right?.id ? JInk.pen : JInk.rule
                  ).frame(width: 10, height: 10)
                  Text(moment.entry.created.formatted(date: .abbreviated, time: .omitted))
                  Text("p. \(j.pageNumber(moment.id))").font(.caption)
                }
              }.buttonStyle(.plain)
            }
          }.padding(4)
        }
        Text("Choose two dates to compare. Repeated words above are filters.").font(.caption)
        let chosen = Array(list.filter { $0.id == left?.id || $0.id == right?.id })
        if facing && chosen.count > 1 {
          Spread(facing: true) {
            ScrollView { page(chosen[0]) }
          } right: {
            ScrollView { page(chosen[1]) }
          }
        } else {
          ScrollView {
            ForEach(chosen) { e in
              page(e)
              Divider()
            }
          }.background(PaperTexture()).modifier(PaperStack())
        }
      }
    }.padding(26).onChange(of: query) {
      earlier = nil
      later = nil
    }
  }
  func page(_ e: ReplayMoment) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(e.entry.created.formatted()).font(JInk.hand(18)).foregroundStyle(JInk.pen)
      Text(e.entry.label).font(JInk.serif(25))
      ForEach(e.excerpts) { a in
        Text(a.heading).font(.headline)
        Text(a.text).font(JInk.serif(19)).textSelection(.enabled)
      }
      Button("Open page \(j.pageNumber(e.id))") { j.go(j.pageNumber(e.id) - 1) }
    }.padding(28).frame(maxWidth: .infinity, alignment: .leading)
  }
}
struct JournalModelChoice: View {
  @ObservedObject var j: JournalSession
  let id: UUID
  let mode: ReflectionMode
  let allowed: Bool
  @State private var models = [String]()
  @State private var selected = ""
  @State private var consent = false
  @State private var message = "No AI provider connected."
  var body: some View {
    DisclosureGroup("Advanced · separate local Ollama annotation") {
      VStack(alignment: .leading, spacing: 12) {
        Text(message)
        Button("Check Ollama on this Mac") {
          Task {
            models = []
            selected = ""
            consent = false
            do {
              models = try await LocalJournalModel().models()
              selected = models.first ?? ""
              message =
                models.isEmpty ? "No local model found." : "Choose a model for this request."
            } catch { message = "Ollama is unavailable. Offline prompts are still available." }
          }
        }
        if !models.isEmpty {
          Picker("Model", selection: $selected) { ForEach(models, id: \.self) { Text($0).tag($0) } }
            .onChange(of: selected) { consent = false }
          Text(
            "Send the first 4,000 characters of this page’s main writing, the chosen approach and reflection instructions to the separate Ollama service at 127.0.0.1:11434. No other entries, titles, tags or check-ins are included. Only proceed if you trust this service. It may retain or forward data. Cancellation cannot recall a sent excerpt."
          )
          Toggle("I authorize this one request", isOn: $consent)
          Button("Send excerpt and generate once") {
            j.attempt {
              try j.requestModel(id, mode: mode, model: selected, consent: consent && allowed)
            }
            consent = false
          }
          .disabled(!allowed || !consent || j.entry(id)?.body.trim.isEmpty != false)
        }
      }.padding(8)
    }
  }
}
