import Foundation

func chunk(_ kind: String, _ bytes: Data) -> Data {
  var size = UInt32(bytes.count + 8).bigEndian
  return Data(kind.utf8) + Data(bytes: &size, count: 4) + bytes
}
var output = Data()
for (n, regular, retina) in [
  (16, "icp4", "ic11"), (32, "icp5", "ic12"), (128, "ic07", "ic13"), (256, "ic08", "ic14"),
  (512, "ic09", "ic10"),
] {
  for (suffix, key) in [("", regular), ("@2x", retina)] {
    let url = URL(fileURLWithPath: ".build/AXON.iconset/icon_\(n)x\(n)\(suffix).png")
    output.append(chunk(key, try Data(contentsOf: url)))
  }
}
try chunk("icns", output).write(to: URL(fileURLWithPath: "AXON.app/Contents/Resources/AXON.icns"))
