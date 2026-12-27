# AXON 3.1 · Hands-free use and costs

## Cost breakdown for this installation

| Component | Required additional charge |
|---|---:|
| AXON app, local signing, updates from this source | $0 |
| Wake detection, macOS on-device speech and spoken replies | $0 per minute |
| Ollama and the installed Gemma 3 4B model on this Mac | $0 per question |
| Local planning, agent previews, focus timers and analytics | $0 |
| Journal encryption, memory links and local backups | $0 |
| Apple Calendar and Reminders imports | $0 |
| Built-in optional web, weather, currency and news queries | $0 in AXON API fees |
| Required monthly subscription | $0 |

No billing integration, paid API key, remote model subscription or Apple developer membership is required for this personal build. The existing runtime and model directory together occupy about 3.7 GB on this Mac. The Mac uses electricity, disk and battery. Live queries and initial downloads consume internet data. Those costs depend on your plan and usage. Public endpoints can throttle, change or stop working. AXON does not switch to a paid provider. A separately configured server or your own subscriptions can have their own costs. This breakdown excludes any cost of using ChatGPT or Codex to develop the app.

## Microphone switch in 3.1.2

Choose AXON’s A icon in the menu bar → Turn Microphone Off. This releases AXON’s microphone, cancels the current voice interaction and keeps your wake preference. OFF stays visible and persists across restarts. Choose Turn Microphone On to restore it. The On or Off button in the command bar shows the current setting and switches it. The separate mic icon starts one command. Other apps can still use the Mac microphone.

For automatic pauses, open Profile → Voice and startup → Only listen while AXON is in front. With this option, AXON stops listening when you switch apps or hide its window. Bring AXON back and close settings to resume. Explicit mute always wins. This option starts off so you can still call AXON from another app.

## Voice check

Open Profile → Voice and startup. Enable “Hey AXON · no training required” and Read replies aloud. Allow Microphone and Speech Recognition when macOS asks. Close Profile, clear drafts and look for MIC. Say “Hey AXON, what time is it?” in one sentence. Wait for MIC to return and ask “Hey AXON, what day is it?” Try “Hey AXON, what is the capital of France?” for local AI. The first model answer may take longer. For audio output use Test spoken reply. Check Sound → Input and Output and Privacy & Security → Microphone and Speech Recognition if needed. On-device recognition needs a supported language and speech assets. Rebuilding a locally signed app may require permission again.

The continuous mode uses Apple's on-device recognizer for ambient speech while armed. Pre-wake words are discarded by the app. Only text following the call enters command handling. No raw audio is saved. The recognizer renews periodically and recovers after input interruptions. Recognition can miss words, briefly pause during renewal or trigger on other people or media. It does not authenticate your voice. Spoken answers can be overheard. Internet lookups can transmit recognized query text to public services. Disable Internet lookups to stay offline.

Listening pauses during replies, sleep, lock, journal use, modal panels, workflows and editing. Mute or Turn Microphone Off disables automatic listening across restarts. Selecting the older acoustic enrollment mode replaces continuous listening. Login is managed by macOS Login Items. The local status field records listener state only, never the words before a wake call.

## Other changes to test

- Profile → Memory Center and planning → Use the previous local AI answer for follow-ups. Ask a local question and then “Explain that more simply.” One exchange expires after three minutes. Temporary mode clears and disables it. With personal memories enabled, review the exchange, copy into a draft and save intentionally. Prior exchange text is never appended to public searches. Memories are ordinary local app data outside the journal.
- Profile → Sources and personalization → Read-only imports. Import Calendar, then opt in to refresh. While AXON runs, it checks the next eight days every minute in the unassigned library. Change a test event in Calendar and verify the time in a new plan. Project-specific imports are snapshots. Disable refresh to stop checks or revoke to remove imports. AXON never edits your calendar.
- Create a personal memory, unlock a writable journal page, select text and share it with Second Brain. Choose Link inside encrypted page and select that memory. Verify the link on the current page after reopening. Lock to hide it, remove the link in Second Brain or edit the page body to invalidate it. A page holds one link. Only a range and memory ID are added inside the vault. No journal text enters the personal memory store. Deleting the memory hides the association and the encrypted page still offers removal.
- Automatic conversation archiving and unrestricted model-driven actions stay off. The model can be wrong. It cannot guarantee answers to every question. See COGNITIVE_ENGINE.md for scheduling and analytics limits.

## Files changed since 3.0

- `AXON_3_1.md`
- `BUILD_ON_MAC.md`
- `COGNITIVE_ENGINE.md`
- `README.md`
- `Resources/Info.plist`
- `Sources/AXON/App/Desktop.swift`
- `Sources/AXON/Engines/HandsFree.swift`
- `Sources/AXON/Journal/JournalModels.swift`
- `Sources/AXON/Journal/JournalProvider.swift`
- `Sources/AXON/Journal/JournalSession.swift`
- `Sources/AXON/Models/Bridge.swift`
- `Sources/AXON/Models/Knowledge.swift`
- `Sources/AXON/Services/Companion.swift`
- `Sources/AXON/Services/ContextBridge.swift`
- `Sources/AXON/Services/LocalAnswers.swift`
- `Sources/AXON/Services/Voice.swift`
- `Sources/AXON/Services/WebFallback.swift`
- `Sources/AXON/Views/Atlas.swift`
- `Sources/AXON/Views/MemoryCenter.swift`
- `Sources/AXON/Views/VoiceOverlay.swift`
- `TESTING.md`
- `Tests/CognitiveTests.swift`
- `Tests/JournalTests.swift`
- `Tests/VoiceTests.swift`
- `VOICE_INTELLIGENCE.md`
- `WAKE_WORD_ARCHITECTURE.md`

## 3.1.1 voice recovery

A partial result may include “Hey AXON” and a question, then change spelling or lose the prefix on the next update. AXON now waits through intermediate corrections. If the final result changes the prefix or never arrives, a locally recognized clock, date or arithmetic question can still be answered. The recovery path never sends an uncertain transcript to a web service or runs a command. For other incomplete requests, repeat just the question while Listening is shown. A clean final transcript still follows the usual approval and privacy rules.

Test with “Hey AXON, what time is it?” in one breath, then retry with a pause after AXON. Let MIC return between tests. If macOS asks again after the update, allow Microphone and Speech Recognition.
