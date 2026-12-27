# Hands-free conversations in AXON 3.2

With the microphone on, say “Hey AXON, what is an action potential?” Wait until the spoken answer ends and the overlay says Listening for a follow-up. Ask “Which two ions did you mention?” and then “Which one flows out?” No wake phrase is needed between those questions. Wait until the listening indicator returns each time. The microphone does not listen over AXON’s speech.

The conversation window lasts 12 seconds after listening reopens. Each new answer opens the next window. Silence, “That’s all”, Cancel, microphone off, locking or sleeping end the conversation. Ending the conversation restores your previous wake mode. Turn Microphone Off stops all input. Your microphone setting is independent of Profile → Voice and startup → Hands-free follow-up questions.

AXON sends up to four recent voice exchanges to the local model to interpret short follow-ups. This conversation buffer stays in memory until the conversation ends. It is separate from the optional Memory Center setting described below. Temporary conversation mode disables follow-up listening. Anyone nearby can be picked up during the listening window. Follow-ups without a wake phrase never run commands or submit questions online. Start a fresh request with Hey AXON for a live lookup or action.

## Questions in AXON 3.1.3

Try “Hey AXON, what is a action potential?” and “What is 2 plus 3 times 4?” Both work offline without the model. Short definitions of several introductory biology terms use built-in answers. A longer explanation or a different subject goes through the general model. Results can be wrong. Current questions depend on available web sources.

Use Profile → Memory Center and planning → Use the previous local AI answer for follow-ups to refer to the previous exchange for up to three minutes. For example, ask “Hey AXON, explain that more simply.” Hands-free conversation mode is a separate setting. Questions from that window and recovered partial questions stay local. Recognized actions still have their own review rules. The microphone, foreground-only option and web settings remain independent.

> **3.1 update**  See [Hands-free use, costs and verification](AXON_3_1.md) for the continuous listener, optional calendar refresh, encrypted memory links and follow-ups. Earlier setup instructions below describe the previous modes.

# Voice in AXON 2.4

## Hands-free setup

Choose the AXON menu bar icon → Set up Hey AXON… → Start setup. Allow Microphone and Speech Recognition if prompted. Wait for each numbered prompt, say “Hey AXON” once and pause. AXON starts local monitoring after three matching samples. When MIC appears, say “Hey AXON”, pause for Listening, then ask “What time is it?” or “How much time is left?” Spoken replies turn on after setup.

Guided setup allows simple questions, daily plans, estimates, help, simple mode and timed focus without clicking Run. Anyone nearby could trigger a spoken response, including personal task details. General questions can use the optional local model. Other actions still require review. Enrollment saves normalized acoustic features locally. It does not verify your identity. Listening pauses during lock, sleep, Journal, drafts and sheets. Once unlocked and ready, it resumes automatically. Mute persists across launches. Choose Turn Microphone On to restore your prior listening mode. Use Forget samples to delete enrollment. The separate Profile enrollment path keeps click confirmation for every match.

## Automatic startup and troubleshooting

The installed setup requests Open AXON at login. If macOS asks, approve AXON in System Settings → General → Login Items & Extensions. Check that Read replies aloud is on and try Test spoken reply in Profile → Voice and startup. If you see no MIC, check both system permissions, close the settings panel, clear command drafts and make sure Remember and listen when AXON opens is enabled. Allow the previous spoken reply to finish. If recognition misses the phrase, try raising sensitivity slightly. Higher settings can cause false activations.

For open questions, enable Answer typed and spoken questions locally. Try “Why does the sky look blue?” after the Listening indicator. The first answer may take longer while Gemma loads. Local AI can be wrong and cannot fetch current facts. Commands still follow AXON's existing access rules. Model responses are never executed.

## First command

1. Open AXON.app. If building from source on macOS 14 or later, run `./build.sh` then `open AXON.app` in the project folder. The app bundle includes usage descriptions that a bare Swift executable lacks.
2. Close any editor, Journal or Profile. Keep the command field empty. Select the mic beside the send arrow or choose Speak to AXON from the menu bar.
3. Grant Microphone and Speech Recognition only if comfortable. Wait for Listening, say “Plan my day”, then pause or choose Finish. Cancel discards an unfinished capture. A submitted action may need a separate confirmation in the main window.
4. Choose your initials → Voice and startup. Select Hold to talk, close Profile, hold the combination while speaking and release to finish. Option–Space remains the compact assistant shortcut. On first use, complete permission prompts via the mic button before using the shortcut.
5. Turn on Read replies aloud if desired. Choose a system voice, speed, volume and reply length. Recognition language affects dictation. Command grammar is English. Use a language with on-device speech available. No cloud recognition fallback runs.
6. Use Turn Microphone Off in the menu bar to end an interaction and disarm wake monitoring. Mute in Profile persists between launches. Disable Open AXON at login in the same section, or check macOS Login Items if approval is pending.

The floating panel shows live transcription, input amplitude and a short reply. Spoken feedback can include personal task information. The full answer or action progress appears in AXON. Async workflow and model results appear there when ready. Reply length limits text to 110, 220 or 350 characters. Keep response open prevents automatic dismissal. Keep transcript retains the last spoken request in that panel until dismissal. No transcript archive is provided. Saved notes, tasks, reminder drafts and command kinds follow their normal storage rules.

## Conversation

Wait for the follow-up indicator before asking another question. The separate reference to a prior command or selected task expires after 45 seconds.

## Limits

[Wake phrase setup](WAKE_WORD_ARCHITECTURE.md) is experimental. [Command examples](VOICE_COMMAND_REFERENCE.md) describe the implemented subset. An installed speech asset, working audio input and user consent are required for live dictation. If permission was denied, check System Settings → Privacy & Security → Microphone and Speech Recognition. If the microphone disappears or the request times out, reconnect it and retry. Rebuilding an ad hoc signed app can require renewed macOS approvals. Source builds and local backups are described in [Build on Mac](BUILD_ON_MAC.md).

### This installation

The normal macOS Login Items list contains /Applications/AXON.app. Manage startup through System Settings → General → Login Items & Extensions. The app’s own toggle may not reflect this separate entry. “Turn Microphone Off” stops automatic listening without removing the login item. To resume, choose Turn Microphone On. If you closed the enrollment window, choose the menu bar AXON icon → Set up Hey AXON… and press Start setup.

## Public information in 2.4

[Internet lookups](INTERNET_LOOKUPS.md) run independently of the local model. Profile → Voice and startup → Internet lookups controls public requests for weather, currency codes, recent headlines and explicit topic searches. Use “Look up NASA” to try it.
