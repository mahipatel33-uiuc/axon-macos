import SwiftUI
import Speech
import AVFoundation
import ServiceManagement

struct VoiceOverlay: View {
  @ObservedObject var voice: Voice
  var body: some View {
    VStack(alignment:.leading,spacing:10) {
      HStack {
        Text("AXON").tracking(3).bold()
        Spacer()
        Button { voice.muted.toggle() } label: {
          Image(systemName:voice.muted ? "mic.slash.fill" : "mic.fill")
        }.accessibilityLabel(voice.muted ? "Unmute" : "Mute immediately")
        if voice.setupVisible {
          if !voice.setupBusy && !voice.muted { Button("Start setup") { voice.beginSetup() } }
        } else if voice.gate.phase == .listening { Button("Finish") { voice.finish() } }
        else if voice.gate.phase == .idle && !voice.muted && !voice.training { Button("Speak") { voice.start() } }
        Button("Cancel") { voice.cancel() }
      }
      HStack(spacing:4) {
        ForEach(voice.levels.indices,id:\.self) { i in
          Capsule().fill(Ocean.accent).frame(height:3+voice.levels[i]*24)
        }
      }.frame(height:28).accessibilityHidden(true)
      Text(voice.status).foregroundStyle(Ocean.foam).lineLimit(voice.setupVisible ? 5 : 3)
      Text(voice.transcript).lineLimit(2).truncationMode(.head)
      Spacer(minLength:0)
    }.padding(18).frame(width:410,height:188).foregroundStyle(Ocean.pearl)
      .background(Ocean.backdrop,in:RoundedRectangle(cornerRadius:20))
      .overlay(RoundedRectangle(cornerRadius:20).stroke(Ocean.line)).environment(\.colorScheme,.dark)
  }
}
struct VoiceSettings: View {
  @ObservedObject var voice:Voice
  @AppStorage("reasoningModel") var model = ""
  @AppStorage("micOnlyInAXON") var foregroundOnly = false
  @AppStorage("wakeHealth") var health = "waiting"
  @AppStorage("voiceStyle") var style = 0
  @AppStorage("voiceConversation") var follow = false
  @AppStorage("autoWebSearch") var autoWeb = false
  @AppStorage("livePublicAnswers") var live = false
  @AppStorage("localVoiceAnswers") var localAnswers = false
  @AppStorage("voiceSpeak") var speak = false
  @AppStorage("voicePin") var pin = false
  @AppStorage("keepTranscript") var keep = false
  @AppStorage("voiceLocale") var language = "en-US"
  @AppStorage("voiceRate") var rate = 0.5
  @AppStorage("voiceVolume") var volume = 0.8
  @AppStorage("voiceID") var voiceID = ""
  @State var login = SMAppService.mainApp.status == .enabled
  @State var loginMessage = ""
  var body: some View {
    DisclosureGroup("Voice and startup") {
      VStack(alignment:.leading,spacing:12) {
        Text("On-device speech only. Commands use English. AXON saves no raw audio. Spoken replies may be overheard.").font(.caption)
        Toggle("Mute microphone",isOn:$voice.muted)
        Toggle("Only listen while AXON is in front",isOn:$foregroundOnly)
        Text("Mute stays on until you turn the microphone back on. With foreground listening, switching apps or hiding AXON pauses the microphone.").font(.caption)
        Toggle("Hey AXON · no training required",isOn:Binding(get:{voice.continuous},set:{ on in
          if on { voice.enablePhrase() } else { voice.setAutomatic(false) }
        })).disabled(voice.muted)
        Text("Listens and transcribes locally while MIC is visible. Say “Hey AXON, what time is it?” in one breath. Anyone nearby can trigger replies. Close settings to resume.").font(.caption)
        if voice.continuous { Text("Last listener state · " + health).font(.caption) }
        Picker("Hold to talk",selection:Binding(get:{voice.shortcut},set:{voice.bind($0)})) {
          ForEach(TalkKey.choices.indices,id:\.self) { Text(TalkKey.choices[$0]).tag($0) }
        }
        Picker("Recognition language",selection:$language) {
          ForEach(SFSpeechRecognizer.supportedLocales().map(\.identifier).sorted(),id:\.self) { Text($0).tag($0) }
          Text("English (US) · default").tag("en-US")
        }
        DisclosureGroup("Experimental wake phrase") {
          Text("First use the command bar mic to allow local speech. Record three short examples of Hey AXON or the same custom phrase. Automatic listening saves sound patterns on this Mac. Enabling monitoring keeps your microphone on while awake. Wait for Listening before speaking a command. Manual samples require confirmation. For hands-free replies use Set up Hey AXON in the menu bar.").font(.caption)
          HStack {
            Button("Learn sample · \(voice.detector.templates.count)/3") { voice.enroll() }
              .disabled(voice.training || voice.detector.templates.count >= 3 || voice.muted)
            Button("Forget samples") { voice.forgetWake() }
          }
          Slider(value:$voice.detector.sensitivity,in:0...1,onEditingChanged:{ editing in
            if !editing && voice.saved && voice.detector.templates.count == 3 { voice.saveEnrollment(guided:voice.directReplies) }
          }) { Text("Sensitivity") }
          Toggle("Remember and listen when AXON opens",isOn:Binding(get:{voice.enabled},set:{ voice.setAutomatic($0) }))
            .disabled(voice.detector.templates.count != 3 || voice.muted)
          if voice.saved { Text("Wake phrase saved on this Mac.") }
          if voice.enabled { Text("Close Profile to begin monitoring. MIC appears in the menu bar.") }
        }.disabled(voice.continuous)
        Toggle("Read replies aloud",isOn:$speak)
        if speak {
          Button("Test spoken reply") { voice.testReply() }
          Picker("Voice",selection:$voiceID) {
            Text("Language default").tag("")
            ForEach(AVSpeechSynthesisVoice.speechVoices(),id:\.identifier) { Text($0.name+" · "+$0.language).tag($0.identifier) }
          }
          Slider(value:$rate,in:0.2...0.65) { Text("Speed") }
          Slider(value:$volume,in:0...1) { Text("Volume") }
        }
        Picker("Reply length",selection:$style) {
          Text("Concise").tag(0)
          Text("Conversational").tag(1)
          Text("Detailed").tag(2)
        }
        Toggle("Hands-free follow-up questions",isOn:$follow)
          .onChange(of:follow) { if !follow { voice.stopConversation() } }
        Text("After each spoken answer, ask another question within 12 seconds. The last four turns stay on this Mac during the conversation. Say “That’s all” to end it. Follow-ups stay offline. Use Hey AXON again for live searches and actions.").font(.caption)
        Toggle("Internet lookups",isOn:$live)
        Toggle("Search when unsure or out of date",isOn:$autoWeb).disabled(!live)
        Text("Eligible public questions go to Bing. Search snippets are summarized locally. Sensitive wording is filtered, but avoid including secrets.").font(.caption)
        Text("Weather, currency, headlines and web lookups send a place, currency pair or search terms to Open-Meteo, Frankfurter, BBC, Google News or Wikipedia. No audio is sent. Try “Weather in London” or “Look up NASA”.").font(.caption)
        if FileManager.default.isExecutableFile(atPath:LocalAnswers.binary.path) {
          Toggle("Answer typed and spoken questions locally",isOn:$localAnswers)
          Text("Gemma receives your question and local clock on this Mac. Answers can be wrong. Online results show a separate source.").font(.caption)
        }
        TextField("Optional local Ollama model for Ask model",text:$model)
        Toggle("Keep response open",isOn:$pin)
        Toggle("Keep transcript until panel closes",isOn:$keep)
        Toggle("Open AXON at login",isOn:Binding(get:{login},set:{ enabled in
          do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginMessage = SMAppService.mainApp.status == .requiresApproval ? "Approve in System Settings → Login Items." : ""
          } catch { loginMessage = error.localizedDescription }
          login = SMAppService.mainApp.status == .enabled
        }))
        Text(loginMessage)
      }.padding(6)
    }
  }
}
