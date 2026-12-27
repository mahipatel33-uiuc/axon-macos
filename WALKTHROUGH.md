# What happens when you pause a task?

Imagine reviewing a pull request when another project needs attention. The review has a timer, an unfinished thought and a document you want to reopen. AXON keeps those pieces with the task.

1. **Capture intent.** The [desktop shell](Sources/AXON/App/Desktop.swift) hosts SwiftUI in AppKit. The [command handler](Sources/AXON/Services/Companion.swift) routes supported requests. A plain timer command does not need a language model.
2. **Account for elapsed time.** Pausing commits elapsed time and clears the active interval. On resumption the clock starts again. Time spent away should never inflate the original session.
3. **Save the checkpoint.** [Local storage](Sources/AXON/Storage/LocalStore.swift) persists a versioned snapshot. A read failure blocks replacement of unreadable state. Snapshot writes are simple for a small library but grow with the history.
4. **Recheck access.** A saved resource can move or lose authorization. [Action checks](ACTION_REGISTRY.md) describe what AXON checks before reopening workspace items.

## Test the boundary

Run `./swift-local test` and read the [task storage tests](Tests/TaskBoardTests.swift). For a separate process-restart check, inspect [the restart harness](Tools/Restart.swift) and run `./restart-test.sh` from the repository root.

A useful manual check is to pause a task, wait a minute, then resume it. The accumulated work should exclude that minute. Repeat with a resource you have moved since saving the workspace and check the feedback.

## Where AI fits

Local reflection is optional. [Journal reflection](INTELLIGENT_REFLECTION.md) has separate data controls. [Web fallback tests](Tests/WebFallbackTests.swift) exercise cases where apparently simple questions contain personal context. Heuristic filters can miss sensitive details, so keep private text out of public lookups.
