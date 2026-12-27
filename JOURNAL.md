# AXON Journal

**AXON 3.2** • [Intelligent Reflection](INTELLIGENT_REFLECTION.md) uses managed local Gemma by default. External Journal processing requires a chosen provider and consent per request. Older provider notes below describe separate tools. See also [voice follow-ups](VOICE_INTELLIGENCE.md).

Open **Journal** in the AXON header, choose **AXON Journal** in the menu bar, press Command–J while AXON is active, or enter `open journal`. Select the white book. The first opening asks for a journal password of at least 12 characters. Use a unique long passphrase and keep it in a password manager. AXON cannot recover it.

## Writing

Each numbered page is an entry. Wide windows show two pages together. Narrow windows show one at a time. Write directly on the ruled sheet. A page grows vertically as you write. The footer changes pages and font size. The top menu has full screen, distraction-free writing, experiments and privacy settings. Close Journal returns to the previous AXON workspace and locks the notebook.

Each entry supports a title, optional tags and self-reported mood, a bookmark ribbon and a favorite star. The page menu shows creation and change times and controls read-only mode and deletion. Use Command–Z and Shift–Command–Z for writing undo and redo. Undo history is local to an editor and intentionally does not survive closing or relocking. **Pages** searches ordinary pages, filters by date and shows experiment history. **Replay** compares selected dates using text excerpts and self-reports. Word repetition can be coincidental.

## Privacy and recovery

- The notebook password opens the encrypted journal. The lock on a page creates a separate password. Choose a different passphrase for each sensitive page. You must enter the page password before viewing or removing protection. A temporary reveal ends on navigation away, journal lock or closing. Protected pages remain excluded from bulk search, replay and readable export even while temporarily open.
- The top padlock locks the entire notebook. Leaving AXON, minimizing Journal, session resignation, display sleep and system sleep also trigger locking. The inactivity timeout defaults to five minutes and is configurable from one to sixty minutes. The application uses events from the notebook window to reset the timer. It does not record keystrokes.
- Use **Journal settings and backup** to save a complete encrypted .axonj file, restore from it, or export unprotected entries as readable JSON. Restore verifies the backup password and replaces the current notebook. Keep separate copies before replacing it. Restore on the initial setup screen also works on a new Mac. Do not put a readable export in a shared folder unless intentional.
- The journal and page passwords are not stored. Losing either can permanently prevent recovery. A backup still requires its original passwords. Older backups do not inherit new locks, edits or deletions. If you forget the journal password there is no reset that recovers the writing.
- Entries have no expiration date. Delete individual pages in their menu or the complete journal in Journal settings. A separate password must be opened to delete a protected page individually. Whole-journal deletion requires the journal password and removes all pages. AXON's assistant reset does not delete the notebook. These actions delete live records, without promising physical erasure from SSDs, backups or snapshots.

## Reflecting by choice

**Reflect** opens a chooser. Local prompts use only the authorized entry. They are available offline, without a model. A temporarily open private page also requires one-use permission. Thought organization groups matching sentences. Conflict exploration looks for wording like “but” and presents two editable perspectives. Closing Reflection makes an optional final insert. Reorder, rewrite or discard sections. All inserts are temporary and never overwrite original writing. Normal writing, saving and closing do not trigger analysis.

**Replay** is a separate user-initiated comparison across unprotected entries. It displays exact excerpts from the source page, recorded moods and repeated words. It does not infer a person's true state. **Personal experiments** are dedicated pages for safe everyday changes, dates, check-ins and before/after observations. They are not treatment recommendations or clinical evidence.

The legacy optional annotation control requires a separately installed, trusted Ollama service with a compatible model on this Mac. That control expects a service on port 11434. The **Check Ollama** action looks up local models without sending writing. A distinct authorization sends one excerpt to the selected service. No remote endpoint or fallback is configured. See [provider details](MODEL_PROVIDERS.md). If unavailable, choose the independent local prompts or keep writing.

If certain immediate-harm phrases appear during a requested reflection, AXON shows a fixed safety note and skips model generation. This narrow English phrase check can miss serious concerns and can misread quoted or historical material. It does not monitor your journal, contact anyone, offer a diagnosis or replace urgent care. The wording draws on [NIMH guidance on immediate safety and human support](https://www.nimh.nih.gov/health/publications/5-action-steps-for-helping-someone-in-emotional-pain).
