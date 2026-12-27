import SwiftUI

enum JInk {
  static let navy = Color(0x0C2934), turquoise = Color(0x54D6CC), ice = Color(0xF2F8FC),
    paper = Color.white
  static let secondary = Color(0x426378), rule = Color(0xC4DDEF), pen = Color(0x15706F)
  static func serif(_ size: CGFloat) -> Font { .custom("Baskerville", size: size) }
  static func hand(_ size: CGFloat) -> Font { .custom("BradleyHandITCTT-Bold", size: size) }
}
struct JournalButton: ButtonStyle {
  var filled = true
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font(.system(size: 13, weight: .semibold)).padding(.horizontal, 16).padding(
      .vertical, 9
    )
    .foregroundStyle(JInk.navy).background(filled ? JInk.turquoise : JInk.ice, in: Capsule())
    .opacity(c.isPressed ? 0.65 : 1)
  }
}
struct JIcon: View {
  let icon: String
  let name: String
  let action: () -> Void
  init(_ icon: String, _ name: String, _ action: @escaping () -> Void) {
    self.icon = icon
    self.name = name
    self.action = action
  }
  var body: some View {
    Button(action: action) {
      Image(systemName: icon).frame(width: 26, height: 27).contentShape(Rectangle())
    }
    .buttonStyle(.plain).help(name).accessibilityLabel(name)
  }
}
struct PageRibbon: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.move(to: .zero)
    p.addLine(to: .init(x: r.maxX, y: 0))
    p.addLine(to: .init(x: r.maxX, y: r.maxY))
    p.addLine(to: .init(x: r.midX, y: r.maxY - 10))
    p.addLine(to: .init(x: 0, y: r.maxY))
    p.closeSubpath()
    return p
  }
}
struct PaperTexture: View {
  var body: some View {
    Canvas { c, size in
      var lines = Path()
      for i in 0..<Int(size.height / 3) {
        let y = CGFloat(i * 3)
        lines.move(to: CGPoint(x: 0, y: y))
        lines.addLine(to: CGPoint(x: size.width, y: y + 0.5))
      }
      c.stroke(lines, with: .color(JInk.secondary.opacity(0.038)), lineWidth: 0.35)
      var dots = Path()
      for i in 1...1150 {
        let x = CGFloat(i * 3181 % 1213) / 1213 * size.width
        let y = CGFloat(i * i * 47 % 1259) / 1259 * size.height
        dots.addRect(CGRect(x: x, y: y, width: 0.8, height: 0.55))
      }
      c.fill(dots, with: .color(JInk.navy.opacity(0.055)))
    }.background(JInk.paper).allowsHitTesting(false).accessibilityHidden(true)
  }
}
struct PaperStack: ViewModifier {
  func body(content: Content) -> some View {
    content.clipShape(RoundedRectangle(cornerRadius: 9))
      .background {
        ZStack {
          ForEach((1...4).reversed(), id: \.self) { i in
            RoundedRectangle(cornerRadius: 9).fill(.white).overlay(
              RoundedRectangle(cornerRadius: 9).stroke(Color(0xBBCFDA), lineWidth: 0.7)
            )
            .offset(y: CGFloat(i) * 1.7).padding(.horizontal, CGFloat(i) * 0.7)
          }
        }
      }.shadow(color: JInk.navy.opacity(0.10), radius: 3, y: 5).shadow(
        color: JInk.navy.opacity(0.15), radius: 19, y: 13)
  }
}
struct Spread<Left: View, Right: View>: View {
  let facing: Bool
  @ViewBuilder let left: () -> Left
  @ViewBuilder let right: () -> Right
  var body: some View {
    HStack(spacing: 0) {
      left().frame(maxWidth: .infinity, maxHeight: .infinity)
      if facing { right().frame(maxWidth: .infinity, maxHeight: .infinity) }
    }.background(PaperTexture()).overlay {
      if facing {
        LinearGradient(
          colors: [
            .clear, JInk.navy.opacity(0.032), JInk.navy.opacity(0.11), JInk.navy.opacity(0.22),
            JInk.navy.opacity(0.08), .clear,
          ], startPoint: .leading, endPoint: .trailing
        )
        .frame(width: 62).overlay(
          Rectangle().fill(.white.opacity(0.6)).frame(width: 0.8).offset(x: 1)
        )
        .allowsHitTesting(false).accessibilityHidden(true)
      }
    }.modifier(PaperStack()).foregroundStyle(JInk.navy)
  }
}
struct JournalCover: View {
  @ObservedObject var j: JournalSession
  var body: some View {
    GeometryReader { g in
      let h = min(580, g.size.height - 48)
      let w = min(h * 0.755, g.size.width - 64)
      Button {
        j.begin()
      } label: {
        ZStack {
          PaperTexture()
          RoundedRectangle(cornerRadius: 4).stroke(JInk.rule, lineWidth: 1).padding(14).padding(
            .leading, 18)
          HStack(spacing: 0) {
            LinearGradient(
              colors: [.white, Color(0xDEEAF0), .white, Color(0xD8E6ED), .white],
              startPoint: .leading, endPoint: .trailing
            ).frame(width: 32)
            Spacer()
            Rectangle().fill(
              LinearGradient(
                colors: [JInk.turquoise, JInk.turquoise.opacity(0.78), JInk.turquoise],
                startPoint: .leading, endPoint: .trailing)
            ).frame(width: 16).shadow(color: JInk.navy.opacity(0.13), radius: 2, x: 1).padding(
              .trailing, 32)
          }
          VStack(spacing: 10) {
            Spacer()
            Mark().fill(JInk.turquoise, style: .init(eoFill: true)).frame(width: 54, height: 54)
            Text("AXON").font(.system(size: 14, weight: .medium)).tracking(5).padding(.leading, 5)
            Text("Journal").font(JInk.serif(min(60, w * 0.16))).padding(.top, 4)
            Capsule().fill(JInk.turquoise).frame(width: 42, height: 2).padding(.top, 5)
            Spacer()
            Label("Open notebook", systemImage: "book").font(.system(size: 13, weight: .medium))
              .padding(.bottom, 40)
          }.foregroundStyle(JInk.navy)
        }.frame(width: w, height: h).modifier(PaperStack())
          .background(alignment: .bottomTrailing) {
            PageRibbon().fill(JInk.turquoise).frame(width: 21, height: 45).offset(x: -78, y: 28)
          }
      }.buttonStyle(.plain).accessibilityLabel("Open AXON Journal").position(
        x: g.size.width / 2, y: g.size.height / 2 - 9)
    }
  }
}
