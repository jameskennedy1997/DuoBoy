// Draws the app icon: swift scripts/make-icon.swift <output.png>
import AppKit
let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
c.translateBy(x: 0, y: 1024); c.scaleBy(x: 1, y: -1)
func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ v: Int) {
    c.setFillColor(red: Double(v >> 16 & 255)/255, green: Double(v >> 8 & 255)/255, blue: Double(v & 255)/255, alpha: 1)
    c.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)); c.fillPath()
}
box(0, 0, 1024, 1024, 0, 0xCECABF)
box(172, 64, 680, 320, 48, 0x54556A)           // frame
box(262, 104, 500, 240, 10, 0x9BAA3C)          // screen
box(203, 210, 28, 28, 14, 0xF23A3A)            // lamp
for (x, y) in [(392.0, 128.0), (568, 128)] { box(x, y, 64, 64, 0, 0x33431C) }   // a pixel smile
for (x, y) in [(328.0, 224.0), (632, 224)] { box(x, y, 64, 48, 0, 0x33431C) }
box(392, 272, 240, 48, 0, 0x33431C)
// The name, in pixel letters: seven rows, and two more for the tail of the y.
let name = [
    "####..............####.............",
    "#...#.............#...#............",
    "#...#.#...#..###..#...#..###..#...#",
    "#...#.#...#.#...#.####..#...#.#...#",
    "#...#.#...#.#...#.#...#.#...#.#...#",
    "#...#.#...#.#...#.#...#.#...#.#...#",
    "####...####..###..####...###...####",
    "..................................#",
    "...............................###.",
]
for (row, line) in name.enumerated() {
    for (column, mark) in line.enumerated() where mark == "#" {
        // A hair over the 22-point grid, so no gaps show between neighbours.
        box(127 + Double(column) * 22, 408 + Double(row) * 22, 22.5, 22.5, 0, 0x9A1F55)
    }
}
box(0, 614, 1024, 10, 0, 0xA5A196)             // hinge
box(252, 660, 92, 276, 14, 0x2A2A2F); box(160, 752, 276, 92, 14, 0x2A2A2F)
box(560, 762, 148, 148, 74, 0x9A1F55); box(728, 690, 148, 148, 74, 0x9A1F55)
try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
