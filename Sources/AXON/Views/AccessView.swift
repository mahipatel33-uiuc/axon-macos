import NaturalLanguage
import SwiftUI

struct AccessView: View {
  @ObservedObject var m: Companion
  var body: some View {
    SheetFrame(title: "Sources and personalization", m: m) {
      HStack {
        Button("Open thought map") { m.openMap() }
        Button("Timeline") { m.contextCommand("timeline") }
        Button("Incubation") { m.incubate("briefs") }
      }
      Text(
        "AXON uses the memories you enter. Choose any additional sources for local mapping. Turning off a source removes its index, links and related briefs."
      ).foregroundStyle(Ocean.muted)
      ForEach(Scope.allCases.filter { $0.mirrored }, id: \.self) { scope in
        Toggle(
          "AXON " + scope.rawValue,
          isOn: Binding(
            get: { m.data.graph.scopes.contains(scope) },
            set: { on in
              if on { m.data.graph.scopes.insert(scope) } else { m.data.graph.scopes.remove(scope) }
            }))
      }
      ConnectorControls(m: m)
      Toggle("Allow connections across projects", isOn: $m.data.graph.cross)
      DisclosureGroup("Private projects and excluded memories") {
        Text(
          "Private projects stay in the original editors. Their data is excluded from mapping, timelines and suggestions."
        )
        ForEach(m.data.projects) { p in
          Toggle(
            "Private · " + p.name,
            isOn: Binding(
              get: { m.data.graph.privateProjects.contains(p.id) },
              set: { on in
                if on {
                  m.data.graph.privateProjects.insert(p.id)
                } else {
                  m.data.graph.privateProjects.remove(p.id)
                }
              }))
        }
        ForEach(m.data.graph.nodes.values.filter { $0.excluded }.sorted { $0.title < $1.title }) {
          n in
          HStack {
            Text(n.label)
            Button("Include") { m.data.graph.nodes[n.id]?.excluded = false }
            Button("Delete") {
              if m.confirm("Delete this excluded memory?", "Delete") {
                var g = m.data.graph
                if n.scope.mirrored { g.ignored.insert(n.id) }
                g.remove([n.id])
                m.data.graph = g
              }
            }
          }
        }
        if !m.data.graph.ignored.isEmpty {
          Button("Reinclude forgotten AXON sources") { m.data.graph.ignored = [] }
        }
      }
      Toggle(
        "Learn from AXON interactions and focus history", isOn: $m.data.preferences.personalize)
      Text(
        "Optional learning stores in-app choices, map visits and ratings locally. Disabling it clears these events. Use Reset to remove retained focus history."
      ).font(.caption)
      if m.data.preferences.personalize && m.data.preferences.retention > 0 { Outcomes(m: m) }
      if m.data.canLearn && !m.temporary { Insights(m:m) }
      Toggle("Offer contextual suggestions", isOn: $m.data.graph.suggestions)
      Toggle("Save context snapshots on pause and progress", isOn: $m.data.graph.recordTimeline)
      Toggle("Consider local time of day for workspaces", isOn: $m.data.graph.clockPreference)
      Toggle("Morning notice for completed analysis", isOn: $m.data.graph.morning)
      DisclosureGroup("Retrieval and connection weights") {
        Text("Experimental ranking settings. These weights have no clinical interpretation.")
        Stepper(
          "Relevance half-life · \(Int(m.data.graph.halfLife)) days", value: $m.data.graph.halfLife,
          in: 1...365, step: 1)
        Slider(value: $m.data.graph.weights.similarity) { Text("Similarity") }
        Slider(value: $m.data.graph.weights.concept) { Text("Shared concepts") }
        Slider(value: $m.data.graph.weights.together) { Text("Co-use") }
        Slider(value: $m.data.graph.weights.recency) { Text("Recency") }
        Slider(value: $m.data.graph.weights.confirmation) { Text("Confirmation") }
        Toggle(
          "English sentence vectors for local items",
          isOn: Binding(
            get: { m.data.graph.semantic },
            set: { on in
              var g = m.data.graph
              if on && NLEmbedding.sentenceEmbedding(for: .english) == nil {
                m.notify("English vectors are unavailable on this Mac.")
                return
              }
              g.semantic = on
              for n in g.nodes.values {
                let vector = on && g.permits(n) ? SemanticSearchService.vector(n.content) : nil
                g.nodes[n.id]?.embedding = vector
              }
              m.data.graph = g
            }))
      }
      Button("Reset personalization…") {
        if m.confirm(
          "Clear session history, feedback, snapshots, briefs and learned preferences? Manual memories and blocked links stay.",
          "Reset")
        {
          m.data.resetLearning()
        }
      }
    }
  }
}
