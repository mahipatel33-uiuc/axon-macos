> **3.1 update**  See [Hands-free use, costs and verification](AXON_3_1.md) for the continuous listener, optional calendar refresh, encrypted memory links and follow-ups. Earlier setup instructions below describe the previous modes.

# AXON verification

Tested locally on Apple silicon, macOS 15.7.9, Swift 6.1.2 and the macOS 15.5 SDK from Command Line Tools. Full Xcode was not required. The results below apply to this development build.

## Phase 1 checks executed successfully

| Check | Observed result |
|---|---|
| `./swift-local test` | Six Swift Testing tests passed. These cover command recognition, ambiguity, unsupported input, missing apps, empty state, task editing and selection, stored workspace paths, resumed and capped intervals, session medians, opt-out, duplicate prevention, revoked access, deleted files, cancellation tokens, planned dates, zero retention, corruption and deletion. |
| `./restart-test.sh` | Three separate processes using the production storage and timer types wrote a task, note and running session, recovered and paused the timer, then verified the pause and erased the test snapshot. |
| `./build.sh` | Release build, native icon generation, local ad hoc signing and strict code signature verification succeeded. Info.plist passed plutil and the .icns header was recognized. |
| `./smoke.sh` followed by `.build/DesktopSmoke` | A native AppKit test process showed the expanded window and status image, switched to compact, submitted a task through an actual text field and Return event, started focus, hid and reopened, paused into a sheet, resumed, saved a note, simplified, switched from settings to routines, and completed a task. It checked a fresh model, denied Safari launch, presented an overdue reminder once, and cancelled a queued opening. |
| `.build/DesktopSmoke --launch-bundle` | Also ran a named routine through NSWorkspace on the built AXON.app. macOS confirmed the bundle path and finished launch after the previous build quit. The app was left running. |
| Visual review | Inspected native view captures of expanded, compact and simplified modes. Rechecked the compact background and pill outlines after correcting them. |

Run from the project root. The desktop harness requires a logged-in graphical session and briefly brings test windows forward. It uses a temporary data directory and skips global shortcut registration. The launch variant opens the ordinary local bundle with its normal preferences. The harness writes captures under .build, which is ignored by Git. The images can include the local account greeting. The restart test uses a temporary directory under .build. SwiftPM may warn about restricted global cache directories. The helper uses a project-local compiler cache.

## Remaining manual coverage

These checks have **not** been verified end to end. Use a disposable macOS account or a test profile for destructive checks.

1. Invoke each global shortcut while another application is active. Check registration conflicts, Escape, previous-app restoration, menu choices, multiple displays, Spaces and sleep.
2. With VoiceOver and Full Keyboard Access, traverse the header, card, command input, actions and sheets. Check focus return, feedback announcements, Reduce Motion, increased contrast, larger text and small displays. An injected Return event does not establish full keyboard or screen reader support.
3. Select trusted test documents and folders through the native picker. Check restore confirmation, actual third-party app launches, system permission prompts and revocation. Cancel between two launches. The automated launch used AXON itself. The storage test verified selected paths without reopening personal documents.
4. Run a full-length session across sleep and a normal application restart. Check reminder rescheduling, category suggestions and task completion triggers. Deterministic timestamp tests and short process restarts cover the underlying calculations.
5. Export a test snapshot, cancel deletion, then confirm deletion. Verify empty state and unchanged external resources. The tests exercise storage deletion directly and do not click the destructive settings button.
6. Verify on macOS 14 and Intel hardware before claiming support there. This build targets the local Apple silicon architecture.

## Phase 2 local validation

Run from the project root using the same Command Line Tools environment. The generated fixtures live in temporary directories. The tests do not read a personal calendar, reminder store or unrelated documents.

| Executed check | Observed result |
|---|---|
| `./swift-local test` | 20 tests passed. The six Phase 1 tests remain, with learning explicitly enabled in the recommendation fixture. New tests cover scoring and unavailable components, duplicate detection, rejection and permanent hiding, unsupported commands, empty retrieval, scope boundaries, co-use, paths, editing and merging, graph persistence, placement serialization, private projects, legacy decoding, deletion and cache invalidation. |
| Context, sources and privacy | Tests exercised the friction threshold, suppression during focus, recovery task selection, saved resource preview, bookmark retention, timeline cleanup, reset, folder names, bounded UTF-8 import, PDFKit extraction from a generated PDF, a missing path and revocation. No real personal document was opened. |
| Queue and provider | Checked recurring questions, negative wording, perspective selection, exclusion of unselected material, unavailable provider, deadline eligibility, a blocked scope, power deferral, reloaded queue, cancellation during processing, successful stored brief and deletion of dependent work. Tests inject power availability for both states. |
| Synthetic performance | One debug run built 5,000 short nodes, constructed postings and found a specific title in approximately 0.085 seconds. This excludes disk I/O, natural-language vectors, long inputs and UI rendering. It is an observation on this machine, not a performance guarantee. |
| `./restart-test.sh` | Three processes passed the running timer, paused timer, note and deletion checks using the updated model. Legacy migration used a synthetic JSON record with the optional graph absent. |
| `./smoke.sh` followed by `.build/DesktopSmoke --phase2` | The native harness ran the original desktop flow and added test memories, a link, map, sources, draft, manual snapshot, timeline, recovery and local review. It checked completion and removal of the dependent brief and link. The Mac was in Low Power Mode. The final run exercised the user-initiated short pass. No power setting was changed. |
| Visual and accessibility inspection | Captured and inspected native sheets for map, source controls, memory entry, timeline and review. The harness uses a real field editor and Return event for the home command. It drives most secondary commands through the state owner. This does not test every button, drag gesture, permission dialog or VoiceOver interaction. |
| `./build.sh` and normal launch | Release version 2.0 built. The app passed strict ad hoc signature verification and plist validation. The inactive older AXON instance quit normally. NSWorkspace launched the new bundle and NSRunningApplication reported finished launch. |

## Remaining Phase 2 checks

Verify global shortcut conflict behavior, the full accessibility matrix, pointer interactions and bookmarks across physical displays, real Calendar and Reminders access, system permission revocation, vector asset availability, consented third-party document opening, actual sleep and wake, manual import refresh and multi-day retention. A synthetic migration test cannot establish compatibility with every possible historical snapshot. Review [the roadmap](DEVELOPMENT_ROADMAP.md) for unimplemented capabilities.

## AXON Journal 2.1

On macOS 15.7.9 with Swift 6.1.2 the final local run of `./swift-local test` passed **27 tests**, including all 20 existing tests. The additional tests cover journal commands, password failures, per-page encryption, protected-page editing, inaccessible search and readable export, one-use reflection authorization, late callback cancellation, model selection and payload scope, backup restore, read-only pages, deletion, idle expiry, experiment persistence, external-change conflicts, decomposition, conflict prompts, chronological evidence and safety handling. Model response tests use an isolated fixture. They do not send real writing.

- `./journal-restart-test.sh` passed. A separate process reopened a temporary encrypted notebook, verified ordinary writing and a private page, authenticated that page separately, confirmed export exclusion, and removed the test journal.
- `./smoke.sh` and `.build/DesktopSmoke --phase2 --journal` passed together. The harness typed through a native NSTextView and verified the saved text after insertion, undo and redo. It checked assistant state after returning, absence of the synthetic journal body from assistant JSON, page relocking, library filtering and the prior desktop checks.
- Native fixture renders were inspected for the cover, creation form, spread, protected placeholder, conflict insert, replay and experiment pages at wide and narrow widths. The initial check found clipping and a false file-conflict report. The revised editor and encrypted-byte comparison passed a rerun.
- `./build.sh`, strict signature verification and plist validation passed. Launch Services reported the updated AXON.app finished launching. No journal credential was created in the user's app.

Remaining validation includes a live trusted Ollama model, stronger model-safety evaluation, actual Mac lock and sleep events, full-screen and reduced-motion interaction, full VoiceOver navigation, file dialogs on different volumes, very large notebooks and an independent security assessment. The screenshots use synthetic entries. The written design brief was available without the referenced mockup.

## Voice 2.2 validation

On this Apple silicon Mac, Swift 6.1.2, the release build and strict code signature check passed. The Swift Testing suite passed 34 tests. VoiceTests exercises gate denials and stale callbacks, revocation at finalization, acoustic matching, shared onsets, command ordering, literal notes, private task omission and conversation expiry. Tests of authorization decisions use supplied states. They do not exercise actual OS permission prompts.

Run from the project root.

```sh
./swift-local test
./restart-test.sh
./journal-restart-test.sh
./smoke.sh
.build/DesktopSmoke --phase2 --journal
swiftc -O -module-cache-path .build/modules Sources/AXON/Engines/WakeWordDetector.swift Tools/WakeCheck.swift -o .build/WakeCheck
.build/WakeCheck
```

Both restart scripts passed. DesktopSmoke used a temporary store and verified the panel, cancellation, spoken-text handoff, draft preservation, keyboard entry, routine permission refusal, cancellation, graph views, local incubation and journal isolation. It bypassed microphone input. WakeCheck feeds in-memory system synthesis directly into the detector. Initially “Hey Jackson”, “Hey Axel” and “Hey Siri” also matched. After tightening the threshold and testing the final 100 ms separately, eight positive examples matched and 16 negative examples were rejected. This is one synthetic voice, six alternate rates and paired clean and low-noise trials. The same data informed tuning. This is a regression fixture, not a field accuracy estimate. The timed run took 8.33 s including synthesis and processing, with 10.22 s user CPU and 1.23 s system CPU. This offline run cannot estimate listening power.

### Manual tests still needed

1. With a consenting tester, allow and deny both OS prompts. Test a missing language, unplug a headset mid-command and revoke access during capture. Verify the microphone turns off and no partial intent runs.
2. Try manual dictation, push-to-talk release, interruption, spoken replies, mute, one follow-up, lock, sleep and login on a disposable profile. Check VoiceOver, keyboard focus and reduced motion.
3. Enroll independently, log missed triggers across speakers and distances and count false triggers per hour in quiet, conversation, music and TV. Compare idle and armed CPU and Energy Impact in Activity Monitor over equivalent periods. Check actual battery drain unplugged.
4. Verify the live local model with nonprivate questions and test the optional login item and real multi-app confirmations separately. No paid or cloud service was contacted for these checks.

The final local build matched the installed bundle byte for byte, passed strict signature verification and launched as the sole AXON instance from /Applications/AXON.app with a visible 734 × 575 window.

The hands-free update passed all 35 Swift tests, including the single-command allowlist. The desktop smoke test verified setup presentation, cancellation without capture, and clock query routing. The installed app matched the signed release and opened both the main window and the setup panel. Actual microphone enrollment needs the speaker.

### Persistent wake phrase and local speech answers

The installed build passed all 39 tests with AXON_MODEL_TEST=1, including a real Gemma 3 4B answer via AXON's own process launcher and loopback adapter. The native desktop, Phase 2 and journal smoke checks passed. Tools/WakeRestart.swift used three independent test processes to write, match and forget synthetic templates. Muting and stopping persistently disarm automatic listening. The sleep and unlock test covers state transitions, not a physical lock cycle. Speech synthesis reported a completed test greeting. This does not prove that the selected audio output was audible.

On this Mac the app's Service Management registration returned unavailable. A standard per-user macOS login item was added and verified to point to /Applications/AXON.app. Inspect or remove this entry in System Settings → General → Login Items & Extensions. AXON's own startup toggle can show off for an entry created by macOS. No logout or restart was forced. Live enrollment accuracy and a full reboot remain manual checks.

To exercise local model inference from the project, run `AXON_MODEL_TEST=1 ./swift-local test` with the runtime installed. Default tests skip actual model generation. To exercise file persistence in isolation, run the following.

```sh
swiftc -module-cache-path .build/modules Sources/AXON/Engines/WakeWordDetector.swift Sources/AXON/Services/WakeProfile.swift Tools/WakeRestart.swift -o .build/WakeRestart
d=$(mktemp -d .build/wake-check.XXXXXX)
for mode in write reload verify; do .build/WakeRestart "$mode" "$d"; done
rmdir "$d"
```

## Questions in 2.3

All 43 tests ran with AXON_MODEL_TEST=1. QuickAnswerTests covers natural phrasing, leap day, cross-midnight conversions, arithmetic and command separation. The standalone desktop harness initially lacked speech permission metadata. Its test executable now embeds its own plist and blocks voice capture. A typed model assertion failed on one run. The diagnostic rerun after the interrupted model processes exited passed, including a Paris answer from Gemma, day and time routing using supplied text, focus, incubation and journal isolation. Run ./smoke.sh then .build/DesktopSmoke --questions --phase2 --journal with the local runtime installed. The signed release launched from Applications with local answers enabled. No live microphone input was tested.

## Internet lookups in 2.4

46 automated tests passed with the optional model probe gated by its environment setting. Tools/LiveCheck.swift verified weather, forecasts, currency conversion, general and topic news, Wikipedia and a combined search against real endpoints. The desktop harness passed with --live --phase2 --journal, including weather, conversion, a superseded news request and journal isolation. The installed signed app launched with livePublicAnswers enabled. Real microphone dictation was not tested. Endpoint availability can change.

```sh
swiftc -module-cache-path .build/modules -D DESKTOP_SMOKE Sources/AXON/*/*.swift Tools/LiveCheck.swift -o .build/LiveCheck
.build/LiveCheck
./smoke.sh
.build/DesktopSmoke --live --phase2 --journal
```

### Timer sound

`./swift-local test` checks the four macOS sound files, the five fading chimes, cancellation, mute and single playback. DesktopSmoke advances a focus session across its deadline and checks that only one alert starts. Both checks intercept playback. To check audible output, use Preview under Profile → Focus preferences and compare it to a one-minute focus session. Check that stopping early stays silent.

### Voice input in 2.5.2

Run `./swift-local test --no-parallel` to exercise quiet buffers, loud peaks, unchanged source audio, input switching, stalled streams and wake detection after background noise. DesktopSmoke checks setup and cancellation without using a physical mic. For hardware verification, enroll at normal speaking distance, confirm the bars move, and try “Hey AXON”, pause until Listening, then “What time is it?” Repeat after the reply and after switching the default input.

### Task workspace

- `./swift-local test --no-parallel` runs the task store, migration, scheduling, filters, ranking, voice routing, undo, step order and focus accounting checks. Set `AXON_TASK_AI=1` to include the installed local model against a fictional task.
- `./restart-test.sh` checks optional fields, step progress, paused time and stored totals across processes.
- `./smoke.sh && .build/DesktopSmoke --tasks --phase2 --journal` exercises an isolated macOS app, saves a title via the keyboard, checks task focus, and captures the normal board, side editor and compact form in .build. For manual checks, drag a card within a section in Manual order, drag steps using their handles, and try the journal selection menu on a disposable entry. Confirm the warning before exporting and verify Cancel leaves the task list unchanged.

## AXON 3.0 Cognitive Engine

Run `./swift-local test --no-parallel` for the complete Swift suite. The 3.0 verification run passed 74 tests. Optional model and network probes use their existing environment gates. The core engine needs neither. Run `./swift-local test --filter Cognitive` for the focused deterministic checks.

Run `./restart-test.sh` and `./journal-restart-test.sh` to verify cross-process storage. Run `./smoke.sh && .build/DesktopSmoke --tasks --engine --phase2 --journal` in a graphical Mac session. These harnesses use disposable fixtures. The desktop checks exercise a supplied multi-step transcript, the preview, persisted batch, undo, a memory request without automatic consent, the simplified view, task editing, focus, map and journal. They do not record microphone input or contact a real calendar.

Use the exercises in [the engine guide](COGNITIVE_ENGINE.md) for live permissions and manual checks. The synthetic checks include overlapping events, spring and autumn clock changes, protected time, earliest starts, task dependencies, partial failures, calendar pressure, permission revocation, no-history operation and private research projects. They do not demonstrate clinical outcomes.

## AXON 3.1

The serial Swift test run passed 77 tests, including repeat wake calls, false prefixes, calendar consent and replacement, encrypted link persistence, locking and invalidation. The desktop smoke harness ran with --questions --tasks --engine --phase2 --journal using a disposable store and the existing local Gemma runtime. It checked local question answering, supplied time/day transcripts, the task board, preview, disk approval, undo and journal isolation. The repeat wake parser fix was validated by the final Swift test run. Live microphone pickup, audible output, user calendar contents and actual reboot are separate manual checks. See [3.1 check sheet](AXON_3_1.md).

## AXON 3.1.1

79 serial tests passed. The exact phrase “Hey AXON, what time is it?” produced a local clock response after simulated loss, omission and revision of the wake prefix. This is a transcript test. Audible playback and real voice acceptance require a live check.

## AXON 3.1.3

83 serial Swift tests passed. Run the isolated DesktopSmoke harness with --study --questions --fallback --live for the typed and transcript paths, local model, public search, weather, exchange rates and cancellation. In this run, the exact “What is a action potential” question gave the same offline answer in both paths. A simulated spoken follow-up asked about voltage. Gemma correctly described the rise in voltage as sodium enters. A separate spoken question about Italy and a typed question about France passed. The voice test intercepts the response before speech synthesis. It does not record a user or verify audible output. Live providers and model output can change.

## AXON 3.2

Run from the project folder on a Mac with Swift and the developer tools.

```sh
./swift-local test --no-parallel
AXON_EVALUATE_REFLECTIONS=1 ./swift-local test --skip-build --filter reflectionModelEvaluation
./smoke.sh
.build/DesktopSmoke --journal --conversation --mic-switch --reflect
./build.sh
codesign --verify --strict AXON.app
```

The ordinary suite passed 88 tests on the development Mac. The live evaluation is opt-in and returns early during ordinary tests. The dedicated run with the installed Gemma 3 4B passed all eight modes in about 112 seconds. The shared synthetic fixture includes a changed meeting, a deadline and mixed feelings. The check requires a valid response, a relevant detail and eight different opening fields. Some replies sounded formal or used third person. This small test cannot measure empathy, factual reliability or safety in general.

Tests/ReflectionTests.swift also includes short synthetic safety, ambiguity, shared-topic, empty, hostile and long inputs. A test double exercises cancellation, unreachable service, isolation, approval, storage and original-text preservation. Live cloud transmission is intentionally excluded. The desktop fixture uses an isolated store and injected voice transcripts. It does not test room noise, microphone permissions, playback acoustics or wake-word detection. For manual checks use [the eight mode walkthrough](INTELLIGENT_REFLECTION.md) and [the voice example](VOICE_INTELLIGENCE.md).

The desktop smoke run before retry tuning passed. It verified Gemma annotation from a second synthetic entry about drawing and an essay, preservation of the original, journal isolation, editor undo and redo, and two contextual follow-ups about ions. The voice fixture also verified that a follow-up command cannot launch Safari and that stop and mute clear the thread. The release bundle passed strict code signature verification, file comparison and a launch check from /Applications. This is a locally signed Apple silicon build.

The first revised-prompt evaluation returned a model availability error during guided questions with desktop testing running concurrently. This can happen even with an installed runtime. Keep the entry open, check the model and retry after other inference completes. AXON never redirects failed requests to the cloud.

A separate model run also failed, so concurrent testing does not fully explain the issue. Earlier experiments with Ollama schema enforcement showed intermittent provider errors, including during recovery. Build 18 asks for direct JSON with an explicit template, checks the schema and selected unsafe language inside AXON, and allows up to two local retries. External requests are single-use. A failed check never silently switches providers or substitutes scripted feedback.

Build 18 passed all 88 ordinary tests. The separate live evaluation passed all eight modes in 96.4 seconds without a retry. The responses referenced the meeting, deadline, time constraint and competing priorities in different ways. One successful run does not guarantee future availability or quality.
