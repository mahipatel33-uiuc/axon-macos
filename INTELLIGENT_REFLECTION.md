# AXON 3.2 • A moment to reflect

Open **Journal**, unlock a page, choose **Reflect**, choose a mode and leave **On this Mac** selected. Press **Reflect with AXON**. A private page needs one more permission each time. To write without feedback, choose **Keep writing in silence**. Turning off **Enable AI reflections** disables the Journal model controls until re-enabled. Writing alone never starts a reflection.

## Try every mode

Use a disposable page with this synthetic example.

> I felt frustrated when Sam moved the library meeting without asking. I have a biology report due Friday and only twenty minutes tonight. I finished the first graph. I want to help Sam but I also want to protect my study time. I am relieved and still worried.

Choose **Change mode** between runs. Generation varies. Check for these features, and question anything that goes beyond the page.

|Choose|What to check|
|---|---|
|Just let me vent|Look for a brief acknowledgment of the disruption, without advice or a question.|
|Positive encouragement|Check whether the first graph gets credit while the deadline still matters.|
|Constructive suggestions|Check two optional steps against the twenty-minute limit. Open **Use this option…** and cancel. Verify your tasks are unchanged.|
|Alternative perspectives|Check for two possible explanations. Sam’s intentions should remain uncertain.|
|Thought organization|Compare events and feelings with the original. Both relief and worry can coexist.|
|Guided reflection questions|Answer the first question with “I need to finish the graph labels first.” Choose **Continue reflecting** and check whether the new question adapts. **Show more questions** reveals the others.|
|Explore a conflict|Check for competing needs and a possible boundary without attributing blame or pressuring contact.|
|Closing Reflection|Check that the report and meeting can remain unresolved. Tomorrow’s intention is optional.|

Expand **Reflection Insights** to compare what the model heard with its tentative reading. **Regenerate** requests another draft. **Continue reflecting** includes your reply and recent dialogue. Both replace the draft on success. **Save reflection** adds an annotation to the encrypted notebook without editing the writing. Open **Saved reflections** under the entry to continue from a copy or delete one. **Dismiss** discards the working copy. Check that locking during generation hides everything and reopening shows only saved versions.

## Boundaries and consent

- Generation uses the first 4,000 characters of the open page body and up to the last 1,400 characters of this reflection dialogue. Late material can be missed. Split long entries if necessary. No other page, voice history, calendar or task list goes into this request.
- **Thought patterns** asks separately before comparing the selected two pages locally. It reuses the map’s vocabulary extraction, shows up to twelve shared terms and dated examples, and creates no permanent graph. A protected second page is excluded. Overlap cannot establish psychological trends or shifts in mood.
- Only a confirmed suggestion can leave Journal as an editable task, reminder or goal draft. The plan option opens a preview without copying text. Review before saving. Shared drafts leave notebook protection. The model cannot schedule work or operate tools.
- Safety phrases can switch the result to a conditional human-support note. This English check can miss danger and can misread quotations. AI output can misinterpret facts, feelings or advice despite validation. AXON provides no clinical care or safety monitoring.
- Saved reflections are omitted from the readable export. Keep encrypted backups secure. Deleting an annotation does not erase earlier backups or anything sent to an outside provider.

## How it works and what it costs

The old chooser generated rule-based inserts. Its separate optional model control needed an independently running service. The new default reuses AXON’s existing Gemma 3 4B via Ollama on loopback. It needs no account, subscription, API key or additional download on this configured Mac. Storage, power and memory are still required. Another Mac needs the runtime at `~/Library/Application Support/AXON.local/Runtime/ollama-0.40.25/ollama` and `gemma3:4b` in its Ollama model library. Neither is bundled in the source or app archives. **Use text prompts** explicitly selects the older rules. The advanced local annotation control remains independent.

AXON targets macOS 14. This Mac runs macOS 15 with the 15.5 SDK. [Apple’s SystemLanguageModel](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel) needs macOS 26 or later, compatible hardware and an available Apple Intelligence model. The installed local runtime covers this Mac without raising the deployment target.

ReflectionSession checks page access and consent, tracks the request and rejects stale results. ReflectionEngine separates untrusted writing from the mode instructions, asks for structured JSON and checks keys, length and selected unsafe wording. ReflectionTransport checks runtime availability, retries a failed local generation up to twice and never switches providers automatically. Only approved text flows out through the desktop integration. AXON adds no journal content logging. No application can guarantee the behavior of system diagnostics or third-party providers.

**External provider** is optional and may cost money. Supply a trusted HTTPS chat completions endpoint supporting JSON responses, model name and any bearer key. Review the page excerpt and dialogue. Each send requires confirmation. Credentials are held temporarily and never saved, so no Keychain setup is needed. Redirects are blocked. Cancel stops waiting but cannot recall a request. The provider can retain data. No live cloud service was used in testing.

See [file changes](REFLECTION_FILES.md), [testing](TESTING.md) and [hands-free conversations](VOICE_INTELLIGENCE.md).
