# Native architecture

The Swift package has one executable and a Swift Testing target. Desktop is an AppKit accessory application delegate. It owns the window, menu bar item, registered Carbon hotkey, previous application and one-second refresh timer. A single SwiftUI hosting view keeps the command draft across window changes.

Home renders the current task and command bar. SettingsView presents preferences. Editor switches between short forms in one sheet. Companion is the main-actor state owner and command router. Memory contains Codable value types joined by UUID. A project links notes and tasks. The selected task owns the context, and a parked session lives on an inactive task. Only one active interval exists. Working seconds equal previously accumulated seconds plus positive wall time since start, capped at the plan. Pausing clears the start date.

LocalStore writes a versioned JSON snapshot on state changes. Load failure disables writes to preserve the unreadable snapshot. Large libraries could require an indexed database and off-main-thread saves. History retention applies to command kinds, activities and ended sessions.

IntentProvider returns a closed Intent enum. CommandParser is the only provider. A future model should propose typed intents with provenance, require user review, validate parameter bounds and resolve references against locally approved identifiers. Keep provider output separate from AppKit. Access and the workflow executor must retain final authority. Never pass generated instructions to a shell. A workflow token becomes invalid on cancellation. Each pending resource is checked again before NSWorkspace dispatch.

## Phase 2 extensions

[Thought Pattern Mapping](ADVANCED_INTELLIGENCE.md) retains the same target and command router. New intents open temporary SwiftUI sheets or use the existing focus card. A computed data setter reconciles permissions and source IDs before publishing and saving the value snapshot. KnowledgeGraphStore owns nodes, edges, observations, spatial layouts, snapshots and jobs. The [graph guide](KNOWLEDGE_GRAPH.md) and [memory guide](MEMORY_ARCHITECTURE.md) describe the data flow.

The timeline and predictive workspace share ApplicationReference and the original NSWorkspace execution gate. The graph cannot initiate a launch. ContextBridge handles explicit imports. A single utility-priority worker handles bounded review jobs and the main actor verifies state and permissions before publishing. The restart test now includes the graph dependencies. The original storage filename remains stable for migration.

## Journal module

Journal is part of the existing AXON executable. Desktop owns a lazy JournalWindowController with an AppKit window and SwiftUI content. Opening the notebook preserves the existing assistant window and model. The general parser recognizes only navigation commands. Journal does not route writing to Companion, command history, KnowledgeGraphStore or the incubation queue.

Files under Sources/AXON/Journal have separate responsibilities.

| File | Responsibility |
|---|---|
| JournalWindow | Window lifecycle, inactivity resets, application and session lock notifications |
| Stationery, JournalView | Notebook cover, paper texture, binding, page turn, navigation, library, authentication and backup controls |
| JournalWriting | Native ruled NSTextView, per-view undo manager, entry controls and experiment pages |
| JournalSession, JournalModels | In-memory authorization state, edits, timeouts, encrypted commits, page filtering, restore and deletion |
| JournalVault | Password derivation, authenticated envelopes and owner-only storage |
| JournalIntelligence | Deterministic reflection, decomposition, conflict, replay and closure logic |
| JournalProvider | Optional one-shot Ollama transport and cancellation |
| JournalReflection | Consent, editable temporary inserts and chronological comparisons |

The active notebook is a versioned encrypted snapshot. Every committed edit rewrites the snapshot atomically. The session compares its prior encrypted bytes with the on-disk file to detect competing edits. A protected page is sealed separately before the outer snapshot is written. At most one protected page is temporarily open. The bulk projection accepts only ordinary records. Leaving the notebook releases the model, keys and temporary annotations. A generation token prevents late callbacks from reopening them. The application imposes no entry count limit, but full-snapshot serialization, encryption, memory and disk cost increase with notebook size.

## Voice and routing in 2.2

Voice owns AVAudioEngine, an on-device speech request and system synthesis. VoiceGate stamps each capture with a UUID so cancelled and repeated callbacks cannot execute. The optional acoustic tap uses WakeWordDetector and no dictation service. VoiceOverlay displays input and review status in an NSPanel. TalkKey and Shortcut distinguish Carbon signatures. Desktop supplies window, lock and journal boundaries. Conversation retains limited references. CommandPlan normalizes and bounds actions, and Companion uses the existing workflow success path to continue a plan. See [action registry](ACTION_REGISTRY.md).
