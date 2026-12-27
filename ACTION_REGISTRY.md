# How AXON executes commands

CommandPlan normalizes an optional greeting and parses English text into the closed Intent enum. Conversation resolves short-lived references. ActionRegistry derives a case identifier without the associated text and classifies view, local change, application and workspace actions. Companion.dispatch and advance handle those intents. The registry is internal. Permission and verification code lives in the handlers and Access. No runtime plug-ins can register arbitrary instructions.

| Intent family and parameters | Check and confirmation | Execution and result |
|---|---|---|
| tasks, today, notes, search(query), map(request), review(objective), context(key), help | Local displays. Graph and timeline use scoped information. | Open the relevant view or show a response. Review needs explicitly selected sources. Close the panel to abandon a draft. |
| journal | Stop voice and open the separate locked notebook. | Normal journal authentication applies. No content returns to the router. |
| task(title), note(body), remind(title), save, complete | Direct local saves for supplied task or note. Reminder and checkpoint use editors. Task completion can invoke a previously configured routine. | LocalStore persists state. Saving errors surface separately. No automatic undo of submitted changes. |
| focus(minutes), duration(minutes), pause, resume, stop, simple, normal | Validate 1–240 minutes and confirm session replacement. | Session or display state changes. A duration-less focus opens options. |
| open(name) | Resolve an installed bundle, check the app toggle, display its path and require confirmation. | NSWorkspace must return a running app. No assertion about the app’s internal state. |
| workspace(name), restore | Check each resource against app and file toggles and readability. Confirm a saved selection unless a routine has explicit advance authorization. | Launch in order. A cancellation token suppresses later dispatches. A document launch acknowledges only the macOS handoff. |
| askModel(question) | An explicitly configured local model and confirmation of the text. | Show unverified text only. The Cancel question button discards pending output. |
| clarify, unsupported | No executable handler. | Request clarification or show help. |

Plans support up to six ordered open, workspace, restore, recap and timed focus steps. Review the whole plan and any individual resource prompts. Later steps run only after the previous handoff succeeds. A routine embedded in a plan uses its resources and target. Its optional final editor is skipped. Missing resources, cancellation and failure stop remaining steps. Already opened items stay open. Duplicate routine IDs within two seconds are refused. Different commands are not globally deduplicated.

Automatic follow-ups and manual Profile wake activations require review. The guided menu setup enables immediate answers for the HandsFree allowlist of single commands. These include plan and task questions that can speak personal information aloud and timed focus starts. Replacement of an existing session still needs confirmation. Microphone input never authenticates the speaker. There are no handlers for external communications, payments, security changes, deleting or reorganizing files, or generated shell commands. Retrieved text and model output never enter the executor.

Typed and spoken questions outside the command set can enter the local answer service when enabled. Saved routine names are checked first. The service uses a fixed local binary and a fixed serve argument. The question and current local clock accompany system instructions in a loopback chat request. The response cannot be converted to an intent. An explicitly configured custom typed model still requires per-request confirmation. Without a custom model, Ask model uses the enabled managed model. QuickAnswer supplies read-only fact intents from the clock, calendar and supported decimal operations.

## Automatic search in 2.5

[Internet lookups](INTERNET_LOOKUPS.md) explains how AXON sends eligible public questions to Bing when local knowledge is insufficient or time-sensitive. Summaries use local Gemma and display source links. Profile → Voice and startup → Search when unsure or out of date controls the automatic fallback.
