# AXON Thought Pattern Mapping

AXON finds relationships in the information you choose. It cannot read thoughts, sense neural activity or determine a mental state. Start with `remember …` and save an idea. Add a second memory. Type `show my thought map` and select an item. Scroll down to inspect its source, revise it, follow a link or start a review. The map starts with a small selection. List provides text-based selection and the same inspection tools. The project picker defaults to the current task’s project, or None for unassigned items.

## Commands and controls

| Command | Behavior |
|---|---|
| remember this / remember a title | Opens a memory draft. Choose the type and optional project, description and tags. |
| connect my ideas / show my thought map | Opens a native map. Solid lines indicate confirmed links and dashed lines indicate suggestions. |
| show connections between my projects | Opens the multi-project scope only if enabled. |
| what topics do I keep returning to? | Shows recurring vocabulary, recent additions, open questions and eligible revisits. Imports can look like newly emerging topics. |
| how are these two ideas connected? | Select an item, choose the other in Connect with and use Find path. |
| find my unfinished ideas / what did I decide about this project? | Selects unfinished idea or decision records. |
| find attention / what information do I have related to attention? | Searches authorized memory. Short and unrecognized terms rely on literal matching. |
| spaces | Opens the shared canvas. Expand Spaces and arrangement to create a layout. |

To add a memory to a named space, select it in Full map, switch to a space and use Add or group selection. Positions, group names and viewport bookmarks are saved for named spaces. The full-map layout is temporary. Drag the background to pan, use the slider or pinch to zoom and select Center to reset the viewport. Automatic arrangement requires confirmation. No force layout runs in the background. Selecting links, pinning, merging and reviewing work in List. Spatial dragging still requires a pointer.

## Evidence and ranking

Words are case and diacritic folded and tokenized with a short English stop list. Terms shorter than three characters are dropped. Shared normalized terms and tags generate candidates. At least two shared terms, a shared nonempty tag, two shared focus-session visits, or project membership are required. Recency alone cannot generate an edge.

The initial weights are 0.35 for TF-IDF cosine similarity, 0.25 for Jaccard overlap or a tag match, 0.20 for shared-session evidence, 0.10 for recency and 0.10 for confirmation. The semantic toggle averages lexical and local vector cosine when both vectors exist. IDF is 1 + log((N+1)/(df+1)). Co-use saturates at three sessions. Recency uses the older interaction and configurable half-life. Missing signals contribute no weight. The score divides by the sum of available positive weights. Zero total weight yields zero. These are engineering starting points, with no statistical interpretation as confidence.

Shared vocabulary can be accidental. Dependency, reuse and idea-combination labels are hypotheses even when the textual overlap is directly observable. Check the two sources. Confirm, edit, reject or permanently hide the suggestion. Explicit links can be removed. Inspect older matches in the connection list. Revisit counts require optional interaction learning. For gap and conflict checks use a review assignment.

## Spoken graph requests

“Connect my ideas” opens the graph. “Show my research space” looks for a unique saved name. A new-space request prefills a name for manual creation. “Find everything I have about attention” searches enabled sources within the selected scope. Inspect an item for provenance. Review and contradiction requests open the existing source and perspective selector. They do not establish a relationship or start research without review. Journal writing and transient voice audio are excluded.
