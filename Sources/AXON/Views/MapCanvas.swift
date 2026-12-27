import SwiftUI

struct MapCanvas: View {
  let nodes: [Node], edges: [Edge], selected: UUID?, space: Space?, choose: (Node) -> Void,
    save: (Space) -> Void
  @State var zoom = 1.0
  @State var pan = CGPoint.zero
  @State var manual = [UUID: CGPoint]()
  @GestureState var delta = CGSize.zero
  @GestureState var magnification = 1.0
  @State var dragging: UUID?
  @State var offset = CGSize.zero
  static func location(_ i: Int) -> CGPoint {
    CGPoint(x: 108 + 202 * (i % 3), y: 52 + 92 * (i / 3))
  }
  var scale: Double { min(3, max(0.4, zoom * magnification)) }
  func point(_ n: Node) -> CGPoint {
    let p =
      manual[n.id] ?? space?.positions[n.id]
      ?? Self.location(nodes.firstIndex(where: { $0.id == n.id }) ?? 0)
    return CGPoint(
      x: p.x * scale + pan.x + delta.width + (dragging == n.id ? offset.width : 0),
      y: p.y * scale + pan.y + delta.height + (dragging == n.id ? offset.height : 0))
  }
  func color(_ n: Node) -> Color {
    let group = space?.groups[n.id] ?? ""
    if group.isEmpty { return Ocean.accent }
    return [Ocean.accent, Ocean.foam, Ocean.muted, Ocean.pearl][
      group.utf8.reduce(0) { $0 + Int($1) } % 4]
  }
  var body: some View {
    ZStack(alignment: .topLeading) {
      Ocean.navy.contentShape(Rectangle()).gesture(
        DragGesture().updating($delta) { v, d, _ in d = v.translation }.onEnded { v in
          pan.x += v.translation.width
          pan.y += v.translation.height
        })
      Canvas { c, _ in
        let positions = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, point($0)) })
        for e in edges {
          if let a = positions[e.from], let b = positions[e.to] {
            var p = Path()
            p.move(to: a)
            p.addLine(to: b)
            c.stroke(
              p, with: .color(Ocean.line),
              style: StrokeStyle(lineWidth: 2, dash: e.confirmed ? [] : [4, 4]))
          }
        }
      }.allowsHitTesting(false)
      ForEach(nodes) { n in
        Button {
          choose(n)
        } label: {
          VStack(spacing: 5) {
            Circle().fill(color(n)).frame(width: 10, height: 10)
            Text(n.label).lineLimit(2).multilineTextAlignment(.center)
            if let group = space?.groups[n.id], !group.isEmpty {
              Text(group).font(.caption).foregroundStyle(Ocean.foam)
            }
          }.frame(width: 148).padding(6).background(
            Ocean.marine, in: RoundedRectangle(cornerRadius: 12)
          ).overlay(
            RoundedRectangle(cornerRadius: 12).stroke(selected == n.id ? Ocean.accent : Ocean.line))
        }.buttonStyle(.plain).accessibilityLabel(n.title).scaleEffect(scale).position(point(n))
          .simultaneousGesture(
            DragGesture(minimumDistance: 5, coordinateSpace: .named("map")).onChanged { v in
              dragging = n.id
              offset = v.translation
            }.onEnded { v in
              let p = point(n)
              let dest = CGPoint(x: (p.x - pan.x) / scale, y: (p.y - pan.y) / scale)
              manual[n.id] = dest
              if var s = space {
                s.positions[n.id] = dest
                save(s)
              }
              dragging = nil
              offset = .zero
            })
      }
    }.coordinateSpace(name: "map").frame(height: 282).clipShape(RoundedRectangle(cornerRadius: 16))
      .simultaneousGesture(
        MagnifyGesture().updating($magnification) { v, s, _ in s = v.magnification }.onEnded { v in
          zoom = min(3, max(0.4, zoom * v.magnification))
        })
    HStack {
      Slider(value: $zoom, in: 0.4...3) { Text("Zoom") }
      Button("Center") {
        pan = .zero
        zoom = 1
        manual = [:]
      }
      if var s = space {
        Button("Bookmark view") {
          s.bookmark = pan
          s.zoom = zoom
          save(s)
        }
        if let p = s.bookmark {
          Button("Return") {
            pan = p
            zoom = s.zoom
          }
        }
      }
    }
  }
}
