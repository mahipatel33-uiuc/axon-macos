import SwiftUI

@main struct Icon {
  @MainActor static func main() throws {
    let tile = ZStack {
      RoundedRectangle(cornerRadius: 192).fill(Ocean.backdrop)
      Mark().fill(Ocean.accent, style: .init(eoFill: true)).frame(width: 598, height: 598)
    }.frame(width: 840, height: 840).frame(width: 1024, height: 1024)
    for n in [16, 32, 128, 256, 512] {
      for scale in 1...2 {
        let render = ImageRenderer(content: tile)
        render.scale = CGFloat(n * scale) / 1024
        let bitmap = NSBitmapImageRep(cgImage: render.cgImage!)
        try bitmap.representation(using: .png, properties: [:])!.write(
          to: URL(fileURLWithPath: ".build/AXON.iconset/icon_\(n)x\(n)\(scale==2 ? "@2x":"").png"))
      }
    }
  }
}
