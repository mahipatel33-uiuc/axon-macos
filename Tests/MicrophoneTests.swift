import Testing
import AVFoundation
@testable import AXON

@Test func microphoneGainAndHeadroom() throws {
  let format = try #require(AVAudioFormat(standardFormatWithSampleRate:48000,channels:1))
  let input = try #require(AVAudioPCMBuffer(pcmFormat:format,frameCapacity:1024))
  input.frameLength = 1024
  let src = try #require(input.floatChannelData?[0])
  let signal = MicrophoneSignal()
  for i in 0..<1024 { src[i] = 0.0001 }
  #expect(signal.prepare(input,amplify:true) === input)
  for i in 0..<1024 { src[i] = 0.005 }
  for _ in 0..<12 { _ = signal.prepare(input,amplify:true) }
  #expect(signal.level > 0.015 && signal.level < 0.021)
  #expect(src[0] == 0.005)
  src[512] = 0.7
  let output = signal.prepare(input,amplify:true)
  #expect(output.floatChannelData![0][512] <= 0.901)
  src[512] = 0.98
  #expect(signal.prepare(input,amplify:true) === input)
  #expect(signal.prepare(input,amplify:false) === input)
}

@Test func stalledOrSwitchedInput() {
  var health = InputHealth(device:"built-in",now:0)
  health.received(at:2)
  #expect(!health.interrupted(running:true,device:"built-in",now:4))
  #expect(health.interrupted(running:true,device:"built-in",now:6))
  #expect(health.interrupted(running:false,device:"built-in",now:3))
  #expect(health.interrupted(running:true,device:"headset",now:3))
  #expect(health.interrupted(running:true,device:nil,now:3))
}

@Test func quietWakeAfterRoomNoise() {
  var detector = WakeWordDetector()
  let quiet = [Float](repeating:0.0001,count:16000)
  #expect(detector.consume([Float](repeating:0.01,count:48000),rate:16000) == nil)
  #expect(detector.consume(quiet+quiet,rate:16000) == nil)
  let quietInput = [Float](repeating:0.0025,count:9600)
  #expect(detector.consume(quietInput+quiet,rate:16000) != nil)
}
