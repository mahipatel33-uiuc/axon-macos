# Data and authority

**AXON 3.2** • [Intelligent Reflection](INTELLIGENT_REFLECTION.md) uses managed local Gemma by default. External Journal processing requires a chosen provider and consent per request. Older provider notes below describe separate tools. See also [voice follow-ups](VOICE_INTELLIGENCE.md).

The general assistant stores plain JSON under ~/Library/Application Support/AXON.local/memory-v1.json. The directory is created with owner-only access and the file is set to mode 0600. This local build is ad hoc signed and does not use App Sandbox. macOS permissions still apply. Window frames use UserDefaults. Optional Journal annotation and Ask model use separate prompts over a local loopback connection. AXON has no telemetry, key logger or screen capture service. Carbon registers the chosen shortcuts.

The profile starts with the first part of the Mac account name. Notes, task progress, entered text, time records, reminder dates, resource paths and preferences may be sensitive. Logs store command kinds and action feedback that can include filenames or errors. History defaults to 30 days. Zero disables event logging and prunes retained history. Disable learning to stop retaining new session samples. Reset session history to forget existing samples.

Opening apps and opening selected files are separate opt-ins. Named launches require confirmation. Routine confirmation can be waived explicitly per routine. Restore always asks. AXON stores paths, so a replacement at the same path may differ from the original. Only select trusted resources. Other apps can access networks or perform their own actions. Cancel prevents remaining dispatches and cannot undo an existing launch.

Profile → Memory and privacy exports readable JSON or erases the local snapshot. Exports, backups, opened apps and original user files remain untouched. No secure disk erasure is promised. Future credential integrations should use Keychain with separate authorization.

## Phase 2 consent

New and migrated profiles start with behavioral personalization off. The Phase 1 switch was enabled by default and cannot prove consent. Migration preserves legacy records within their existing retention settings, detaches learning and creates an empty graph. This happens on load and is written on the next saved change. Do not use an older AXON version to edit Phase 2 data. Older encoders discard unfamiliar fields.

Manual entries are local. Profile → Sources and personalization controls inclusion of AXON tasks, notes, projects, intentions, routines and sessions separately. Session mapping additionally requires learning. Private projects stay out of the map, recommendations, new behavioral samples and context snapshots. Their source materials remain available in the original editors. Use the separate cross-project control to allow mixed analysis. Treat project privacy as a retrieval boundary within the app, not a separate encrypted vault. The ordinary AXON search, original editors and full export are still user-controlled access to underlying data.

| Connector | Requested access and stored data | Revocation |
|---|---|---|
| Original AXON records | Local, read-only source mirrors with original IDs. Sessions carry category and end date. | Turn the corresponding scope off to purge mapped copies. |
| File or PDF | Individually chosen local file up to 10 MB. UTF-8 or PDFKit text, up to 24,000 characters and at most 30 PDF pages. No OCR, scripts or content execution. | Forget an item or revoke the group. AXON checks path readability on activation and before processing. |
| Folder | Up to 100 immediate nonhidden names, no recursion or file contents. | Forget the folder or revoke the group. |
| Saved URL | Only an entered HTTP(S) URL. No page download. Avoid links with secret query strings. | Forget the URL or revoke links. |
| Calendar / Reminders | EventKit requests macOS full access after a separate prompt. The connector only reads up to 50 upcoming titles and dates in seven days, calendar name and identifier. Reminders are incomplete items due in that window. | Revoke imported data in AXON. Revoke system permission separately in System Settings. AXON checks authorization when activated and before processing. |

Imports are local copies. External edits and deletions are not continuously synchronized. Reimport or remove outdated records. Revocation also invalidates dependent graph links and briefs. There is no continuous monitoring. Selected file access for mapping is separate from permission to open an item with NSWorkspace.

Learning records only AXON interactions, session IDs and dates, task starts, deferrals, completions, map views, optional ratings and explicit responses. Automatic snapshots are separately off by default. The history window prunes observations. Disabling learning clears interaction events and accepted-workspace counts. Reset personalization clears focus samples, observations, strategy and workspace choices, snapshots including bookmarks, pending jobs and briefs. Explicitly saved memories, graph corrections and private-project choices remain. Delete assistant data to erase the entire general store. Journal has separate deletion controls.

A review assignment stores its objective, material IDs, checks, lenses, budget, deadline, status and result. The local rules interpret selected text as data only. They have no file-opening, shell, messaging or network action. Exports are plain JSON, including retained revisions, paths, embeddings and briefs. Anyone with access to an export may read it.

## Journal security boundary

The journal file is ~/Library/Application Support/AXON.local/Journal/notebook.axonj. New directories and the file use owner-only permissions. The existing assistant JSON, its export, activity history, context bridge, snapshots and behavioral learning have no journal ingestion path. Journal's ordinary activity never invokes an AI service.

Apple CommonCrypto derives 256-bit keys from journal and page passwords using PBKDF2-HMAC-SHA256, 600,000 iterations and independent 32-byte random salts from Security. CryptoKit AES-GCM supplies authenticated encryption and fresh nonces. Separate associated data binds the journal format or private page UUID. The outer encrypted file covers page order, dates, titles, text, private records and preferences. Private records hold only their encrypted envelope and ID inside that outer file. See [Apple CryptoKit sealing](https://developer.apple.com/documentation/cryptokit/aes/gcm/seal%28_%3Ausing%3Anonce%3Aauthenticating%3A%29) and [OWASP password storage guidance](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html).

Session keys are derived when needed and held in memory only. No password, reusable raw key, plaintext journal index or biometric bypass is stored. This build uses passwords and does not implement a separate PIN, Touch ID or Keychain recovery path. Distinct page passwords matter. Anyone who knows both credentials can open the page. A compromised device, screen access while open, explicit copying, an authorized provider, user exports and operating-system backups are outside this protection. Swift values may have temporary memory copies. This implementation does not promise memory zeroization or secure physical disk erasure.

The separate model action is optional. Its data boundary and limitations appear in [Model providers](MODEL_PROVIDERS.md). Cancelling a request prevents late display but cannot recall transmitted bytes. Unauthenticated, unavailable or nonconsenting sessions cannot request page analysis.

## Voice 2.2

The microphone is inactive by default. The mic button asks for Microphone and Speech Recognition. A separate optional enrollment uses microphone access for one sample at a time. Background monitoring needs its own opt-in and shows MIC in the menu bar. Active command listening uses the waveform panel. Turn Microphone Off disarms the detector. Mute persists in UserDefaults. No voice recognition authenticates a person.

Speech requests require on-device recognition. AXON does not send audio to a model or write raw audio files. A recognition result stays in the panel only if configured. A dictated task or note becomes normal assistant data. A custom typed model requires confirmation. When local answers are enabled, typed and spoken general questions go directly to the AXON-managed loopback service together with the local time, date and time zone. Turn off Answer typed and spoken questions locally in Voice and startup to disable this path. A model service is a separate process and can log content. An app reference or task ID can remain in memory for 45 seconds. Three acoustic templates are kept under ~/Library/Application Support/AXON.local/Voice/wake-v1.plist with owner-only file permissions. This file contains sensitive derived features. It is not separately encrypted. No raw recordings are saved. Forget samples or erase AXON memory to delete it. Login registration and other voice preferences are independent. Stop and mute persistently disarm listening.

Hands-free follow-ups without another wake phrase can answer questions locally, without running actions or searching online. Up to four exchanges remain in a temporary conversation buffer. Manual Profile wake activations require review. The guided menu setup enables immediate answers for the HandsFree allowlist of single commands. These include plan and task questions that can speak personal information aloud and timed focus starts. Replacement of an existing session still needs confirmation. Anyone near an active manual mic could issue commands. Use mute in shared environments and leave spoken output off for private work. Test revocation via System Settings. Missing permissions should prevent new commands. The setup and field limitations are in [Voice](VOICE_INTELLIGENCE.md).

## Public information in 2.4

[Internet lookups](INTERNET_LOOKUPS.md) run independently of the local model. Profile → Voice and startup → Internet lookups controls public requests for weather, currency codes, recent headlines and explicit topic searches. Use “Look up NASA” to try it.

## Automatic search in 2.5

[Internet lookups](INTERNET_LOOKUPS.md) explains how AXON sends eligible public questions to Bing when local knowledge is insufficient or time-sensitive. Summaries use local Gemma and display source links. Profile → Voice and startup → Search when unsure or out of date controls the automatic fallback.
