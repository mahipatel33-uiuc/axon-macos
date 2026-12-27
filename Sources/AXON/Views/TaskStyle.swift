import SwiftUI

struct TaskButton: ButtonStyle {
  var selected = false
  var quiet = false
  var pill = false
  @Environment(\.isEnabled) private var enabled
  func makeBody(configuration: Configuration) -> some View {
    Surface(
      label: configuration.label, selected: selected, quiet: quiet, pill: pill,
      pressed: configuration.isPressed
    )
    .opacity(enabled ? 1 : 0.4)
  }
  private struct Surface: View {
    let label: ButtonStyle.Configuration.Label
    let selected: Bool, quiet: Bool, pill: Bool, pressed: Bool
    @State private var hover = false
    var body: some View {
      label.font(.system(size: 12, weight: .semibold)).padding(.horizontal, quiet ? 6 : 11)
        .padding(.vertical, quiet ? 6 : 9)
        .foregroundStyle(selected ? Ocean.ink : hover ? Ocean.foam : Ocean.pearl)
        .background(
          selected ? Ocean.accent : hover ? Ocean.teal : quiet ? .clear : Ocean.sea,
          in: RoundedRectangle(cornerRadius: pill ? 30 : 11)
        )
        .overlay(
          RoundedRectangle(cornerRadius: pill ? 30 : 11).strokeBorder(
            hover ? Ocean.foam : quiet || selected ? .clear : Ocean.line)
        )
        .opacity(pressed ? 0.58 : 1).contentShape(Rectangle()).onHover { hover = $0 }
    }
  }
}
extension View {
  func taskSurface(_ fill: Color = Ocean.marine, border: Color = Ocean.line, radius: CGFloat = 16)
    -> some View
  {
    background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(border)
          .allowsHitTesting(false))
  }
  func taskField() -> some View {
    textFieldStyle(.plain).padding(11).taskSurface(Ocean.navy, radius: 11)
  }
}
struct TaskFlow: Layout {
  var gap: CGFloat = 6
  func layout(_ width: CGFloat, _ views: Subviews) -> ([CGPoint], CGSize) {
    var x: CGFloat = 0
    var y: CGFloat = 0
    var h: CGFloat = 0
    var w: CGFloat = 0
    var points = [CGPoint]()
    for v in views {
      let s = v.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
      if x > 0 && x + s.width > width {
        x = 0
        y += gap + h
        h = 0
      }
      points.append(CGPoint(x: x, y: y))
      w = max(w, x + s.width)
      x += s.width + gap
      h = max(h, s.height)
    }
    return (points, CGSize(width: w, height: y + h))
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    layout(proposal.width ?? .infinity, subviews).1
  }
  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    for (p, v) in zip(layout(bounds.width, subviews).0, subviews) {
      v.place(
        at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y),
        proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
  }
}
struct TaskCheck: View {
  let done: Bool
  var action: () -> Void
  @Environment(\.accessibilityReduceMotion) var reduce
  var body: some View {
    Button(action: action) {
      Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.system(size: 21))
        .foregroundStyle(done ? Ocean.accent : Ocean.muted).contentTransition(
          .symbolEffect(.replace))
    }.buttonStyle(.plain).accessibilityLabel(done ? "Mark incomplete" : "Mark complete")
      .transaction { if reduce { $0.disablesAnimations = true } }
  }
}
struct TaskCalendar: View {
  let label: String
  @Binding var value: Date?
  var highlighted: Bool? = nil
  @State private var open = false
  var body: some View {
    Button {
      open.toggle()
    } label: {
      Label(label, systemImage: "calendar")
    }.buttonStyle(TaskButton(selected: highlighted ?? (value != nil)))
      .popover(isPresented: $open) {
        VStack {
          DatePicker(
            label,
            selection: Binding(
              get: { value ?? Date() },
              set: {
                value = $0
                open = false
              }), displayedComponents: .date
          )
          .datePickerStyle(.graphical).labelsHidden()
          Button("Use today") {
            value = Date()
            open = false
          }
        }.padding().tint(Ocean.accent)
      }
  }
}

// AppKit may reuse the last editor's small sheet size. Set the initial size once,
// then leave resizing to the user and the board's geometry reader.
struct TaskSheetSize: NSViewRepresentable {
  final class Anchor: NSView {
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      DispatchQueue.main.async { [weak self] in
        guard let sheet = self?.window, let parent = sheet.sheetParent,
          let frame = parent.screen?.visibleFrame
        else { return }
        let wide = parent.frame.width >= 700
        let size = NSSize(
          width: min(wide ? 1110 : 660, frame.width - 54), height: min(755, frame.height - 90))
        sheet.setContentSize(size)
      }
    }
  }
  func makeNSView(context: Context) -> Anchor { Anchor() }
  func updateNSView(_ view: Anchor, context: Context) {}
}
