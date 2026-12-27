> **3.1 update**  See [Hands-free use, costs and verification](AXON_3_1.md) for the continuous listener, optional calendar refresh, encrypted memory links and follow-ups. Earlier setup instructions below describe the previous modes.

**AXON 3.2** • [Intelligent Reflection](INTELLIGENT_REFLECTION.md) uses managed local Gemma by default. External Journal processing requires a chosen provider and consent per request. Older provider notes below describe separate tools. See also [voice follow-ups](VOICE_INTELLIGENCE.md).

# AXON

**Version 2.4** adds [internet lookups](INTERNET_LOOKUPS.md) for weather, news, research topics and exchange rates.

**Version 2.3** answers questions directly in the command bar and through voice. Try “What day and time is it?”, “What time is it in Tokyo?”, “What is 15 percent of 80?” or “Why does the moon have phases?” Built-in answers work without a model. General answers use the optional installed Gemma runtime.

**Version 2.2** adds [voice setup](VOICE_INTELLIGENCE.md), [example commands](VOICE_COMMAND_REFERENCE.md), [experimental wake phrase](WAKE_WORD_ARCHITECTURE.md) and [action permissions](ACTION_REGISTRY.md). Listening starts off.

**[AXON Journal](JOURNAL.md)** is included in version 2.1. Select Journal in the header or enter `open journal`. Journaling and local prompts work offline. Save your journal password securely. The encrypted notebook is separate from assistant memory, exports and reset.

A native macOS 14+ menu bar companion for starting work and keeping your place. Public lookups use HTTPS. Other commands run locally. No account, Python runtime or API key is needed.

Open AXON.app in this folder. Look for the wave-shaped A in the menu bar after closing the window. Option–Space calls the compact assistant, and Escape dismisses it. If the shortcut is taken, use the profile circle to select another. The menu also quits the app.

To build from source, open Terminal in this folder. Run `xcode-select --install` if Swift is missing and accept Apple's installer. Use a Swift 6.1-compatible toolchain. Run `./build.sh` for a local ad hoc signed bundle or `./swift-local test` for tests. Xcode can open Package.swift. Open the locally built AXON.app for desktop use.

## Try a workflow

Create a project from your profile, then choose Add task to link the task, category and first step. Start focus. Pause to save what you finished and optionally select apps or documents. Choose Change task to switch. Return to the task, use the card menu to restore selected resources and resume the timer.

## Commands

Enter submits. Matching is case-insensitive. Replace the example titles, names and counts with your own.

| Type | Result |
|---|---|
| task Read chapter 2 | Capture an unfinished task |
| tasks / show my tasks for today | Open all tasks or filter unfinished tasks by planned date |
| focus / focus 25 / start a 25-minute focus session | Choose a duration or start immediately |
| change my focus duration to 30 minutes | Set the default, from 1 to 240 minutes |
| pause / resume / stop / complete task | Manage the current interval or task |
| remember where I left off / restore workspace | Save context or reopen selected resources |
| continue my last project | Resume the selected task or choose one |
| note Call back / save a note / notes | Capture text, enter note mode or browse notes |
| remind me to finish research | Choose a local reminder time |
| search research | Find tasks, steps, notes and reminders |
| open Safari | Request an installed application |
| start my coding workspace / run Coding | Invoke a named routine created in Profile |
| I'm overwhelmed / help me get started / normal | Simplify or restore the expanded screen |
| help | Show a short reference |

Commands use a fixed grammar. Dates in reminder text are not parsed. Confirm the date in the editor. Reminders require AXON to be running and may wait until a sheet closes. Timers use the system clock across sleep and relaunch. Opening applications and documents requires opt-in in Profile. Only choose trusted items.

See [architecture](ARCHITECTURE.md), [design](DESIGN_SYSTEM.md), [behavior](PSYCHOLOGY_FRAMEWORK.md), [privacy](PRIVACY_AND_PERMISSIONS.md), [testing](TESTING.md) and [roadmap](DEVELOPMENT_ROADMAP.md).

### Local verification

Run `./restart-test.sh` for a cross-process persistence check. Run `./smoke.sh` and then `.build/DesktopSmoke` in a logged-in Mac session for the isolated desktop test. [Testing notes](TESTING.md) distinguish observed results from manual checks still outstanding.

## Phase 2

Start with `remember a title` and edit the draft. Then try `show my thought map`, `refocus`, `snapshot`, `timeline`, `predict workspace`, `incubate` and `briefs`. The Profile menu has **Thought Pattern Mapping** and **Sources and personalization**. AXON asks for no external data at launch. Previous learning preferences require a new opt-in. Keep a separate export before attempting a downgrade.

See the [Phase 2 guide](ADVANCED_INTELLIGENCE.md), [map controls](THOUGHT_PATTERN_MAPPING.md), [memory](MEMORY_ARCHITECTURE.md), [graph](KNOWLEDGE_GRAPH.md), [local reviews](INCUBATION_ENGINE.md) and [provider availability](MODEL_PROVIDERS.md).

## Automatic search in 2.5

[Internet lookups](INTERNET_LOOKUPS.md) explains how AXON sends eligible public questions to Bing when local knowledge is insufficient or time-sensitive. Summaries use local Gemma and display source links. Profile → Voice and startup → Search when unsure or out of date controls the automatic fallback.

### Timer sound

When a focus timer reaches zero, AXON plays the Mac’s Glass chime five times over about 10 seconds, starting at 55% app volume and softening each time. Press **Stop sound** on the main screen to silence it early. Ending a session early stays quiet. Open **Profile → Focus preferences** to preview Bottle, Blow, Pop or Glass, adjust the volume, disable the repeat or turn off the sound. AXON must be running and the Mac awake for an on-time alert. System mute and output volume still apply.

### Microphone and hands-free setup in 2.5.2

The mic button listens for one command. For hands-free use, select **Set up Hey AXON** from AXON’s menu bar menu, click **Start setup**, and say the phrase once per prompt. Speak at your usual distance. After setup, wait for **MIC**, say “Hey AXON”, then wait for **Listening** before asking your question. Close open sheets and finish editing first. AXON saves three sound patterns locally and discards the raw samples.

Command input now boosts quiet speech up to fourfold, with peak limiting on the boost. The meter also works during enrollment. A quiet-input hint means you should check System Settings → Sound → Input. If the microphone stops delivering buffers or switches devices, wake listening reconnects. An interrupted hands-free or click-to-talk request can restart once before any transcript arrives. Repeat an interrupted partial command yourself.

### Tasks in AXON 2.6

Open **Tasks** from the main window or type `tasks`. Use **⌘N** for a new task, **⌘K** for Quick Add, **⌘S** to save, and Escape to cancel. See [Tasks](TASKS.md) for scheduling, voice, focus time and privacy.

## AXON 3.0 · Cognitive Engine

Open **Agent Mode** on Home, or press **⇧⌘P** while the Intelligence card is visible. Check working hours in **Profile → Memory Center and planning** before approving any schedule. Calendar data is an optional read-only snapshot. [Engine guide, algorithms, privacy and verification](COGNITIVE_ENGINE.md) · [Changed files](ENGINE_FILES.md)
