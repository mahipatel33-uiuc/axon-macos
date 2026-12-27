# How AXON makes suggestions

The papers below motivate design hypotheses. They do not validate AXON, its thresholds, or its effectiveness for any condition. The measurement ideas describe future opt-in studies. AXON does not run these studies or transmit telemetry.

## Cognitive load

[Sweller, 1988](https://www.sciencedirect.com/science/article/pii/0364021388900237) studied problem solving and learning. To reduce competing choices, AXON normally shows one selected task. “I’m overwhelmed” temporarily hides the greeting and shortcuts and offers five minutes. A saved next action takes priority over the first unfinished user-entered step. Users can edit steps, switch tasks or exit. The mode flag is transient. Steps and selection persist. This does not measure cognitive load, and five minutes is a design choice. Compare time to start and self-reported effort with and without simplification.

## Self-determination

[Ryan and Deci, 2000](https://pubmed.ncbi.nlm.nih.gov/11392867/) discuss autonomy, competence and relatedness. AXON aims to preserve agency by keeping suggested durations optional, supporting edits and showing completed steps. It stores the chosen duration and step state, with no acceptance score. Social features are absent. Test perceived control and ease of dismissing suggestions.

## Implementation intentions

[Gollwitzer, 1999](https://doi.org/10.1037/0003-066X.54.7.493) describes linking situations to intended actions. A routine stores a manual name, optional task completion trigger, resource paths, optional target and minutes, and a confirmation preference. Only explicit completion or a user invocation can run it. One trigger maps to one routine. A single active execution token and a two-second repeat guard reduce accidental duplicates. This can reduce setup effort but cannot detect outside events. Measure intended starts, accidental starts and cancellations.

## Metacognition and estimation

[Buehler, Griffin and Ross, 1994](https://web.mit.edu/curhan/www/docs/Articles/biases/67_J_Personality_and_Social_Psychology_366%2C_1994.pdf) examined predictions of completion time. AXON helps users compare estimates with previous timed work. Tasks optionally store category, estimate and difficulty. With learning enabled, ended sessions store category, timestamps, planned and active seconds, task identifier and completion flag. For the same nonempty category, filter to completed intervals of at least one active minute, take the last five in completion order and require at least three. Round the median minutes, averaging both middle values for four. The focus editor explains the sample and offers an editable duration. Expiry or explicit task completion qualifies. Stopped sessions do not. A timer measures elapsed unpaused time, including sleep, and cannot establish attention or total project time. Test absolute estimation error on comparable tasks and ask about usefulness.

## Feedback and reinforcement

[Deci, Koestner and Ryan, 1999](https://selfdeterminationtheory.org/wp-content/uploads/2014/04/1999_DeciKoestnerRyan_Meta.pdf) examined rewards and motivation. AXON uses brief informational feedback following saves or completion, with task state and optional local activity records. No points, streaks or escalation. The hypothesis is that clear closure reduces uncertainty. Confirmation alone may have no lasting effect. Ask users whether they know what was saved and whether feedback felt pressuring.

## Cognitive offloading

[Risko and Gilbert, 2016](https://pubmed.ncbi.nlm.nih.gov/27542527/) discuss external supports for cognition. User-entered notes, tasks, project links and timed reminders are stored locally. Search matches text without ranking. Due reminders are presented when the app is running and no editor is open. This may reduce the need to rehearse intentions but depends on later retrieval. Measure retrieval success and forgotten intentions in a consented study.

## Attention residue and resumption

[Leroy and Glomb, 2018](https://experts.umn.edu/en/publications/tasks-interrupted-how-anticipating-time-pressure-on-resumption-of/) studied ready-to-resume plans. Pause freezes elapsed time and optionally requests the user's last action, next action and selected resources. The checkpoint records a timestamp. Switching tasks parks the paused interval with its task. On return the card surfaces saved text. Restoring resources requires confirmation. There is no inference from screen contents. Stale plans and moved files can limit usefulness. Compare time to resume accurately and reported reorientation effort.

## Phase 2 research and evaluation

The features below are design hypotheses. The cited studies concern people, learning or interfaces. They do not establish that AXON detects mental states or improves cognition. A term count is evidence of text reuse. A click is an interaction. Neither proves interest, intent or attention.

### Associative and semantic memory

[Collins and Loftus, 1975](https://bpb-us-e2.wpmucdn.com/faculty.sites.uci.edu/dist/c/571/files/2024/08/CollinsLoftus_PsychReview_75.pdf) describes associative accounts of semantic processing. [The semantic and episodic distinction](https://www.ebsco.com/research-starters/social-sciences-and-humanities/semantic-memory/) motivates organizing concepts separately from episodes. Thought Pattern Mapping uses entered text, tags, project membership and consented joint visits. A lexical threshold precedes weighted ranking, described in the mapping guide. The benefit to test is finding forgotten ideas or useful combinations. Homonyms, duplicated notes, import dates and a short English stop list can distort themes. Compare search success against plain text search. Have users judge sampled links independently and report disagreements separately from rejections.

### Episodic and context-dependent memory

[Godden and Baddeley, 1975](https://onlinelibrary.wiley.com/doi/10.1111/j.2044-8295.1975.tb01468.x) investigated recall in different environments. The timeline records structured task details and approved paths at explicit bookmarks, or on pause, checkpoint, switch during focus and completion when enabled. Recovery uses the selected task or an unfinished saved context, its next step, a project note when permitted and paused duration. This may reduce reconstruction effort. A software cue differs from the original environment. The latest saved checkpoint may be stale. Compare accurate resumption and elapsed time with an ordinary task list and ask about mental effort.

### Prospective memory and implementation intentions

[Einstein and McDaniel, 1990](https://pubmed.ncbi.nlm.nih.gov/2142956/) studied remembering to perform intended actions. AXON links goals to editable task drafts with a resource, obstacle, test and review step. It can use confirmed links and a project routine. The user decides whether to save. Timed reminders and explicit completion triggers provide cues. These default steps may not decompose a complex plan correctly and reminders depend on app availability. Compare intended-action completion, edits needed and irrelevant prompts.

### Distributed cognition and predictive workspaces

[Hollan, Hutchins and Kirsh, 2000](https://escholarship.org/uc/item/8sb9s5rm) discuss cognition across people and artifacts. User-selected resources and source-labeled records are external cues. The workspace ranks authorized checkpoints and targeted routines, then eligible snapshot combinations when learning is enabled. Optional same-hour and accepted-combination signals affect ordering. A preview lets the user withhold individual items. Past availability cannot guarantee future relevance. Measure preparation time, resources removed and failed openings, with feedback on whether the chosen combination helped.

### Spatial memory

[Robertson and colleagues, Data Mountain, 1998](https://www.microsoft.com/en-us/research/publication/data-mountain-using-spatial-memory-for-document-management/) explored spatial document management. Named spaces store positions, user-entered group labels and a viewport bookmark. Dragging changes coordinates and confirmed arrangement sorts by group. This may support stable retrieval cues. Crowding, resizing and motor access are potential failures. Compare retrieval errors and time against list mode, including keyboard and screen-reader users.

### Friction, autonomy and strategy learning

Drawing on the self-determination and metacognition work above, the friction rule examines at most five recent explicit starts or deferrals of the current task. It needs at least three deferrals and five comparable choices on other tasks in the same project. Its deferral fraction must exceed that comparison by more than 0.20. Active focus, a muted task, disabled learning or disabled suggestions suppress the offer. A short recovery becomes preferred after at least three short-start ratings when their net positive count beats the ordinary resume ratings and zero. The thresholds are unvalidated. Legitimate scheduling changes may look like friction. Measure starts after offers, dismissals, time to resume and voluntary ratings. Do not use these observations to judge the person.

### Incubation, creative problem solving and critical review

[Sio and Ormerod, 2009](https://pubmed.ncbi.nlm.nih.gov/19210055/) reviewed effects of breaks in human problem solving. A background program does not reproduce that process. AXON lets the user defer a bounded comparison of selected text. It highlights repeated questions, possible conflicts, shared vocabulary and missing marker words, then offers selected professional review prompts. Version history preserves prior wording. The goal is to surface an alternative or testable next step. Negation is context dependent and missing words do not prove missing evidence. Compare source fidelity, missed conflicts, novelty, useful next actions and review time against a manual checklist. Never treat the role prompts as opinions of independent specialists.

### Optional evaluation

Enable learning under Sources and personalization to record in-app timing and outcomes locally. The feedback section summarizes the current project. Directly entered ratings, explicit retrieval success, reviewed versus dismissed suggestions, and confirmed versus rejected links are interaction measures. A true incorrect-link rate requires independent ground truth. Selection-to-start time excludes cases without an explicit task selection. Workspace time includes deliberation and launch delay. No controlled efficacy study has been run.

## Spoken prompts

“Help me refocus” uses the saved next action. “I’m overwhelmed” simplifies the existing interface. “What is slowing me down?” uses the same opt-in deferral comparison as the task card. Sparse history produces a general small-step suggestion. “How much time should I allow?” requires learning, suggestions and at least three eligible sessions in the same category. The median describes completed focus intervals, not guaranteed completion time. These are planning aids without diagnostic or clinical claims.
