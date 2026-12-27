# Development roadmap

## Current local build

Phase 1 provides native compact and expanded windows, hotkeys, local tasks and notes, reminders, focus timing, pause checkpoints and permission-gated routines. Phase 2 adds the graph, authorized source mirrors, local text and PDF extraction, EventKit import code, a spatial map and list, timeline comparison, recovery, limited strategy and workspace learning and bounded review assignments. See [testing](TESTING.md) for evidence and untested paths.

## Remaining work

1. Validate EventKit consent and revocation on a disposable Mac account, local embedding availability and the complete VoiceOver and keyboard interaction. Add keyboard repositioning and screen-reader descriptions of spatial layout. Exercise multiple displays, actual wake, large real libraries and long-running sessions.
2. Improve large-library responsiveness. The current store persists a complete JSON snapshot, mirrors scan source metadata, visible retrieval reconstructs postings and embeddings can occupy substantial space. Benchmark with lengthy documents before moving to indexed persistence and asynchronous incremental writes.
3. Improve source handling with optional refresh, moved-file reconciliation and narrower Calendar selection. Current file and EventKit imports are bounded snapshots. There is no Google Drive, Docs, GitHub, Notion, Microsoft or research-database integration in the app.
4. Evaluate recommendations with opt-in user feedback. The friction rule covers explicit starts and deferrals. It does not infer confusion, distraction, abandonment or related mental states. Project dependencies, contradictions and knowledge gaps are suggestions from simple evidence. Current spatial grouping is label based. Goal conversion produces editable prompts, without a general task planner.
5. Add a reviewed on-device or individually consented remote model and literature search only after implementing credential storage, per-request disclosures and source validation. Current reviews are deterministic, with no generative reasoning, expert agents, web research, semantic code analysis or autonomous project edits. No provider can be enabled with a key alone.
6. Validate before any external distribution. This local app has an ad hoc signature. No notarization, publication or external distribution was attempted.

## Journal follow-up

Version 2.1 adds a self-contained encrypted notebook and an optional independent Ollama adapter. Future work includes a security review, more language coverage for local reflection prompts, optional device-backed unlock, and performance testing on long journals. No biometric enrollment, remote provider, synchronization or automatic journal-to-graph sharing is enabled.

## Voice implementation sequence

Audit of 2.1 on Apple silicon with Swift 6.1.2 found a Carbon shortcut, accessory window, Companion.submit, deterministic CommandParser, confirmed NSWorkspace executor, local task and focus history, ContextBridge, project graph, timeline, bounded local reviews and a separate journal. No microphone keys, wake detector, command speech service or general model endpoint existed. Preserve local store compatibility and journal separation.

1. Add opt-in microphone and Speech access, a push-to-talk shortcut, command panel, local dictation and synthesis. Exercise denial, lifecycle, routing and compilation before adding a listener.
2. Isolate acoustic wake matching from dictation. Test negative inputs and enrollment before enabling any opt-in monitoring. Field validation needs consenting speakers and real devices.
3. Build ordered plans on the existing workflow gate and saved routines. Verify interruption, cancellation, missing resources and duplicate prevention.
4. Route memory, history, friction and estimates through the existing permission and evidence filters.
5. Connect map and review requests to the existing editors, keeping source selection explicit.
6. Add short-lived context and provider adapters, keeping model results outside action execution.
7. Run regression, bundle and interactive checks. Measure field accuracy, accessibility and energy separately.

### Remaining after the 2.2 local build

Validate on-device dictation, actual microphone input, acoustic accuracy, login, accessibility and energy with a consenting tester. Further work includes a more robust wake model, multilingual grammar, richer follow-up resolution, fully composable routines, per-step plan editing, broader action metadata and more integrations. File organization and Focus switching have no executor. Graph imports are snapshots. Optional Ollama questions do not provide automated web research or general model-driven plans.
