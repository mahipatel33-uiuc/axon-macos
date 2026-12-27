# AXON Thought Pattern Mapping

## Audit and implementation plan

Phase 1 has a single SwiftUI window hosted by AppKit, a timer, UUID-linked JSON records, a deterministic command router, local search and a permission-checked NSWorkspace executor. There are no external dependencies. Six tests passed before changes. Keep the existing home layout and route secondary tools through transient sheets.

1. Add a backward-compatible graph, source scopes, scoring and deletion boundaries. Test migration and exclusions.
2. Reuse the graph for retrieval, a native draggable map, list view, evidence and corrections.
3. Add explicit context snapshots, voluntary friction and strategy learning, recovery and workspace previews.
4. Persist spatial organization and add bounded source connectors and idea histories.
5. Add constrained local jobs with evidence-based briefs and selectable review questions.
6. Exercise the new logic, build the app, smoke-test the desktop and document limitations.

## Implementation and controls

The primary screen still shows one task, one command input and three quick actions. Open Profile → Sources and personalization or use the commands below. The graph starts with direct manual entries. Use the [mapping guide](THOUGHT_PATTERN_MAPPING.md) to add other sources. The ad hoc app uses native SwiftUI, AppKit, Natural Language, PDFKit and EventKit. No new package dependency or network provider is required.

| Command | What happens |
|---|---|
| refocus / what was I doing? / continue where I left off | Opens a recovery prompt inside the focus card. Prefer the current nonprivate task. If none is selected, use an unfinished saved or parked task. |
| postpone | Moves the selected idle task to tomorrow. Only explicit postponements count toward friction. |
| predict workspace | Ranks available saved resources and previews them. Remove individual items, add others, save a routine, dismiss, block or explicitly open. |
| snapshot / bookmark context | Saves a manual bookmark. Automatic capture is a separate opt-in. |
| timeline / what was I working on yesterday? / what was I working on last week? | Opens snapshots with optional date filtering. Compare a selected entry with visible entries. |
| restore my research session from last Friday | Filters by Friday and the literal word research. Preview before opening resources. |
| review idea / incubate / briefs | Select materials, checks and review perspectives, then inspect stored local results. |

A task selection may surface one optional suggestion. Friction takes priority over a workspace. Recommendations are suppressed during running focus and can be disabled. Recovery is explicit. Workspaces rank checkpoint resources, target-linked routines and eligible snapshots using recency, accepted combinations and optional local hour. A preview never gives an unapproved routine future access. Phase 1’s explicit opt-in routine execution remains available.

## Boundaries

The command grammar recognizes specific phrases. Ambiguous references open a picker. The system cannot infer the contents of an arbitrary “this”. Reviews use local checks and structured prompts. See [incubation](INCUBATION_ENGINE.md) and [provider limits](MODEL_PROVIDERS.md). The graph is a local memory aid, with no clinical claims. See [mechanisms and evaluation](PSYCHOLOGY_FRAMEWORK.md), [data rules](PRIVACY_AND_PERMISSIONS.md), [tests](TESTING.md) and [remaining work](DEVELOPMENT_ROADMAP.md).

## Voice and typed commands in 2.2

Both channels use Conversation, CommandPlan and the existing Companion dispatch. Workspaces reuse Access and Workflow. A dated plan combines manual tasks, AXON reminders and explicitly imported calendar and reminder nodes. Re-import earlier calendar snapshots to supply structured dates. The sort uses user priorities, estimates that fit before the next imported event, then planned dates. It does not reserve time, establish actual availability, infer deadlines or update the calendar. The next event may not be a meeting. A saved routine can use an unreserved name as a phrase. Existing target selection and focus offers remain available. [Command reference](VOICE_COMMAND_REFERENCE.md) covers supported combinations and boundaries.
