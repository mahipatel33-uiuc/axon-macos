> **3.1 update**  See [Hands-free use, costs and verification](AXON_3_1.md) for the continuous listener, optional calendar refresh, encrypted memory links and follow-ups. Earlier setup instructions below describe the previous modes.

# Local wake phrase

For automatic spoken answers, use [guided setup](VOICE_INTELLIGENCE.md). The manual Profile workflow below requires review on each wake.

1. First try the mic button and grant both permissions. Open Profile → Voice and startup → Experimental wake phrase.
2. Click Learn sample, say “Hey AXON” once in a quiet room, and pause. Repeat for three examples using the same distance and phrase. A different repeated phrase works as a custom template. Use Forget samples to start over.
3. Turn on Remember and listen when AXON opens. Close Profile and clear any draft. Look for MIC beside AXON in the menu bar. Say the phrase alone, pause until Listening appears, then speak the command. Check the transcript before choosing Run. Press Cancel for a false match.
4. Lower sensitivity if unrelated sounds trigger the panel. Turn Microphone Off disarms listening. Use Profile to forget samples. Enabling automatic listening saves the templates to disk. Launch at login reuses them if automatic listening is still on.

While armed, the input tap measures 20 ms frames. A silence gate ends each candidate after roughly 280 ms. A bank of 28 frequency measurements produces normalized log-energy vectors. Dynamic time warping compares sequences of 16–95 voiced frames with a duration guard. Two of three templates must pass. This matches acoustic similarity, not words or identity. Neither an always-running recognizer nor an external service is involved. Only templates, sensitivity, mode and a format version are persisted. Transient microphone buffers stay in memory.

Capture pauses for speech output, open sheets and active commands. Lock, session resignation, sleep and journal opening pause monitoring. Listening resumes after all blockers clear. Muting disables automatic listening. Enrollment survives restart unless forgotten. Guided enrollment can increase the similarity tolerance if samples vary. A manual command or training may interrupt a reply. macOS controls microphone permission.

This detector has synthetic regression coverage only. A TV, another speaker or a replay could trigger it. Never use it to authenticate. Use push-to-talk until calibrated against actual accents, varying input distances, room noise, false accepts per hour and battery impact. It requires a pause after the phrase and cannot recover words spoken before the Listening indicator.
