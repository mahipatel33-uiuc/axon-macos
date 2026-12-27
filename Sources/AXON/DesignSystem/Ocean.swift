import SwiftUI

extension Color {
  init(_ rgb: Int) {
    self.init(
      .sRGB, red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }
}
enum Ocean {
  static let navy = Color(0x061B29), sea = Color(0x0D2B3B), teal = Color(0x103543),
    marine = Color(0x0B293B)
  static let line = Color(0x215060), accent = Color(0x5CDBCA), foam = Color(0x80E2D5)
  static let pearl = Color(0xE8F5F5), muted = Color(0x92B3BF), hint = Color(0x82A3B1),
    ink = Color(0x052D35)
  static let inset: CGFloat = 26
  static let backdrop = RadialGradient(
    colors: [sea, navy], center: .topTrailing, startRadius: 0, endRadius: 570)
}
struct Mark: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.move(to: .init(x: 1, y: 28))
    p.addLine(to: .init(x: 13, y: 5))
    p.addQuadCurve(to: .init(x: 19, y: 5), control: .init(x: 16, y: -1))
    p.addLine(to: .init(x: 31, y: 28))
    p.addCurve(
      to: .init(x: 17, y: 22), control1: .init(x: 25, y: 28), control2: .init(x: 23, y: 21))
    p.addCurve(to: .init(x: 1, y: 28), control1: .init(x: 11, y: 23), control2: .init(x: 9, y: 29))
    p.closeSubpath()
    p.move(to: .init(x: 10, y: 20))
    p.addQuadCurve(to: .init(x: 22, y: 19), control: .init(x: 17, y: 16))
    p.addLine(to: .init(x: 16, y: 9))
    p.closeSubpath()
    return p.applying(.init(scaleX: r.width / 32, y: r.height / 32))
  }
}
struct Logo: View {
  var body: some View {
    Mark().fill(Ocean.accent, style: .init(eoFill: true)).frame(width: 34, height: 34)
      .accessibilityHidden(true)
  }
}
struct Surf: View {
  var body: some View {
    Canvas { c, s in
      for i in 0..<16 {
        let t = CGFloat(i) / 15
        var p = Path()
        p.move(to: .init(x: 0, y: s.height * 1.02))
        p.addCurve(
          to: .init(x: s.width * 1.1, y: s.height * (0.13 + t * 0.69)),
          control1: .init(x: s.width * 0.52, y: s.height * (1.1 - t * 0.91)),
          control2: .init(x: s.width * 0.57, y: s.height * (0.05 + t * 1.38)))
        c.stroke(p, with: .color(Ocean.accent.opacity(0.24)), lineWidth: 0.8)
      }
    }.mask(LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing))
      .allowsHitTesting(false).accessibilityHidden(true)
  }
}
struct ActionStyle: ButtonStyle {
  var primary = false
  @Environment(\.colorSchemeContrast) var contrast
  func makeBody(configuration c: Configuration) -> some View {
    c.label.fontWeight(.medium).padding(.horizontal, 16).padding(.vertical, 11)
      .foregroundStyle(primary ? Ocean.ink : Ocean.pearl)
      .background(
        primary ? Ocean.accent : Ocean.sea, in: RoundedRectangle(cornerRadius: primary ? 12 : 18)
      )
      .overlay(
        RoundedRectangle(cornerRadius: primary ? 12 : 18).strokeBorder(
          primary ? Ocean.accent : (contrast == .increased ? Ocean.muted : Ocean.line))
      )
      .opacity(c.isPressed ? 0.7 : 1)
  }
}
struct Pill: View {
  let title: String, icon: String, action: () -> Void
  var body: some View {
    Button(action: action) {
      HStack {
        Image(systemName: icon).foregroundStyle(Ocean.accent)
        Text(title)
      }
    }.buttonStyle(ActionStyle())
  }
}
