# Knowledge graph

KnowledgeGraphStore lives alongside the original records in Memory. A Node records a stable UUID, kind, title, text, timestamps, project ID, source and scope, tags, importance, pin, resolution, exclusion and confirmation state, normalized term counts, optional English vector and revision history. Mirrored AXON records reuse their source UUID. Their creation date in the graph is the first import date, since most legacy records have no creation timestamp. Project nodes use their own ID as the project scope.

Edges record endpoints, a directional label, evidence, creation and reinforcement dates, strength, generation and confirmation. The pair key is unordered. Saving a new relationship for that pair replaces the prior label. Path search explores confirmed links in either direction. It shows association, never causal entailment. Automatic candidates are calculated on demand and become durable on confirmation. Editing a manual memory retains the previous text and revision reason. Merge combines text, tags, prior revisions and non-conflicting confirmed links after confirmation.

## Authorization and invalidation

New stores only authorize direct manual entries. ContextBridge mirrors opted-in sources and builds a term index only for inserted or changed text. Reconciliation checks original UUIDs and permission scope before persisting a mutation. Removal drops derived nodes, connections, placements, observations and jobs. A private project excludes manual records from analysis, preserving the originals. Disabling cross-project mode removes cross-scope links and mixed-source jobs. Explicit rejection and permanent hiding both suppress the pair indefinitely. A deliberate new manual link overrides that suppression.

This is a local graph over a JSON snapshot. It scans metadata to reconcile changes and constructs an in-memory inverted index for a query. It does not use a database server. Text changes invalidate dependent briefs. Manual statements and copies made by the user can survive deletion of an original. A full export contains those copies and all retained source data.
