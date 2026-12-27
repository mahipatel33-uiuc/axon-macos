# Tasks in AXON 2.6

Open **Tasks** in the expanded window. A wide sheet keeps the board visible beside the editor. In a narrower sheet the editor occupies the full width. Save and Cancel remain visible while fields scroll.

## Capture and review

- **Add Task** requires only a title. Use **⌘S** to save or Escape to go back. Optional chips can be deselected. Category and project management changes take effect immediately. Task fields and subtask changes stay in the draft until saved.
- **Quick Add** recognizes today, tomorrow, this week, high/normal/low priority, and minute or hour durations. Try “Finish biology homework tomorrow, high priority, 45 minutes.” Review the fields, correct any interpretation and save. This parser runs locally without a model. Full natural-language calendar parsing is outside its scope.
- **Break It Down** sends just the task title and a step request to AXON’s local model. Edit suggestions and choose **Accept** individually. Only accepted steps enter the draft. You can always add, edit and reorder steps by hand.
- To make a task from a journal passage, open the unlocked entry, select text in its writing area and right-click **Create AXON task from selection…**. Confirm copying it out of the encrypted journal. Review the resulting draft. Saving makes it part of regular local task memory and subject to your task indexing settings.

## Organize

**Planned** means when to work. **Deadline** means when the result is due. This Week chooses the last day of the current calendar week. Due this week counts unfinished deadlines in the current calendar week. High priority counts unfinished high-priority items. Total and Completed include all projects. These cards stay global while you filter.

An open task is grouped by its earlier planned date or deadline. Today includes tasks planned or due today, even when the earlier date is overdue. Projects filters assigned tasks. Search covers titles, descriptions, categories, projects and steps. Manual sorting allows dragging within one section. Older tasks without a known creation date sort after dated tasks in Created order.

Hover over a card or use its ellipsis for actions. Duplicate opens a fresh draft with new identifiers and unfinished steps. Completion and deletion offer one level of Undo while the notice is present. Undo does not replay a timer, reverse external actions or restart background jobs. Restored work remains paused. Completed tasks can also be reopened directly.

## Focus and recommendations

Use the play button for Current Focus. Switching pauses the previous task. The new task resumes its existing paused timer or starts a session using the estimate or default duration. Estimates can cover up to 1440 minutes, and one focus session is limited to 240 minutes. The active timer remains the existing AXON timer.

Task totals persist independently of optional detailed history. Older totals use only surviving recorded sessions. Expired or never-recorded time cannot be recovered. The existing local memory file uses optional new fields and remains the sole task store. Local activity summaries use permitted projects and learning settings.

**What next?** ranks open tasks outside private projects using due dates, priority, plans, duration fit, difficulty and unfinished steps. Adjust available minutes or skip. **I’m overwhelmed** shows one suggestion at a time when focus is idle, with a five-minute option. Neither feature edits dates or priorities automatically.

## Implementation map

| Area | Files under Sources/AXON |
| --- | --- |
| Dashboard, editor, layout and cards | Views/TaskBoardView.swift, TaskForm.swift, TaskStyle.swift, TaskTile.swift |
| Navigation and summaries | Views/Home.swift, Editor.swift, Outcomes.swift |
| Data, migration, ranking and undo | Models/Memory.swift, TaskBoard.swift, Storage/LocalStore.swift |
| Focus, suggestions and commands | Services/Companion.swift, TaskActions.swift, Recovery.swift, Engines/CommandPlan.swift, DayPlan.swift |
| Journal selection | Journal/JournalWriting.swift, JournalWindow.swift, App/Desktop.swift |

The version is in Resources/Info.plist. Test fixtures live in Tests/TaskBoardTests.swift, Tools/Restart.swift and Tools/DesktopSmoke.swift. The restart harness includes the shared command parser.
