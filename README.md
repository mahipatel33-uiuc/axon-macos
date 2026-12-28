<p align="center"><img src="AXON-Icon.png" width="100" alt="Aqua AXON monogram"></p>
<h1 align="center">AXON</h1>
<p align="center"><strong>Pick up a task where you left it.</strong><br>SwiftUI · AppKit · Local AI · macOS 14+</p>
<p align="center"><a href="WALKTHROUGH.md">Engineering walkthrough</a> · <a href="USER_GUIDE.md">User guide</a> · <a href="ARCHITECTURE.md">Architecture</a> · <a href="PRIVACY_AND_PERMISSIONS.md">Privacy</a></p>

AXON is a Mac menu bar assistant for interrupted work. Pause a focus session, leave a checkpoint, switch projects, then return to the task with your next step and selected workspace resources.

## AXON demo

[**Watch the 36-second AXON demo**](https://mahipatel33-uiuc.github.io/axon-macos/) · [Open MP4](https://mahipatel33-uiuc.github.io/axon-macos/AXON-Demo.mp4) · [Task board walkthrough](demo/walkthrough.gif) · [Still image](demo/tasks.png)

Say “Plan tomorrow” to preview three work sessions before approving them. See how AXON saves a checkpoint mid-slide, resumes the timer and keeps a private journal separate from assistant memory.

[![AXON shows the microphone, proposed schedule, focus checkpoint and encrypted journal](demo/AXON-Demo.gif)](https://mahipatel33-uiuc.github.io/axon-macos/)

*The demo uses sample tasks and a sample journal entry. The voice input is simulated, and the timer is advanced for the walkthrough. The MP4 includes audio.*

## How it works

```mermaid
stateDiagram-v2
    [*] --> Working: Start focus
    Working --> Paused: Save checkpoint
    Paused --> OtherTask: Switch project
    OtherTask --> Paused: Return to review
    Paused --> Working: Resume
    Working --> [*]: Complete task
```

## Try a task switch

On a Mac with Swift 6.1 and the Apple Command Line Tools, run these commands from the repository root.

```sh
./swift-local test
./build.sh
open AXON.app
```

1. Press **Option–Space** and type `task Review the pull request`.
2. Enter `focus 25`, then `pause`. Save a checkpoint such as “Checked the parser. Next, review the empty-input test.”
3. Switch to another task. Return to the review card and resume the timer.

This workflow needs no AI account or microphone. [Build notes](BUILD_ON_MAC.md) · [Command reference](VOICE_COMMAND_REFERENCE.md)

## Design decisions

| Problem | Approach | Implementation |
| --- | --- | --- |
| Two tasks could count the same working time | Keep one active interval and save the paused state with its task. | [Task board](Sources/AXON/Models/TaskBoard.swift) |
| Voice input can be ambiguous | Route commands through a defined set of actions with checks for external effects. | [Action registry](ACTION_REGISTRY.md) |
| A checkpoint can reveal private work | Apply project and retention settings when recording context. | [Recovery](Sources/AXON/Services/Recovery.swift) |
| A journal entry needs different protections | Keep the encrypted notebook separate from ordinary assistant memory. | [Journal vault](Sources/AXON/Journal/JournalVault.swift) |

## Local data and optional services

Ordinary assistant memory uses a local JSON file. The journal has its own password and encrypted storage. [Reflection](INTELLIGENT_REFLECTION.md) can use a local Gemma model. Optional external providers and [internet lookups](INTERNET_LOOKUPS.md) can send data off the Mac. Review [permissions and data flow](PRIVACY_AND_PERMISSIONS.md) before enabling them.

## Verification

The local Swift Testing run passed **88 tests** on Apple silicon. [Task tests](Tests/TaskBoardTests.swift) cover editing and persistence. [Voice tests](Tests/VoiceTests.swift) exercise command handling. [Journal tests](Tests/JournalTests.swift) use temporary data. The [test log](TESTING.md) separates earlier development checks from hardware-dependent scenarios.

Developed with coding assistance from OpenAI Codex. Personal backups, journals, model weights and compiled apps are excluded.

**Related project** · [NOESIS](https://github.com/mahipatel33-uiuc/noesis-macos) explores document retrieval and verifiable calculations in a Mac study app.
