// Draws an app icon for every shell in App/Retro.swift: swift scripts/make-icon.swift
import AppKit

let source = try! String(contentsOfFile: "App/Retro.swift", encoding: .utf8)
let shell = #/Shell\(name: "(\w+)", top: 0x(\w+), body: 0x(\w+), dark: 0x(\w+), ink: 0x(\w+), buttons: 0x(\w+)(.*)\)/#
for match in source.matches(of: shell) {
    let hex = { (s: Substring) in Int(s, radix: 16)! }
    draw(String(match.1), top: hex(match.2), body: hex(match.3), dark: hex(match.4), ink: hex(match.5), buttons: hex(match.6),
         isDark: match.7.contains("isDark: true"), isClear: match.7.contains("isClear: true"))
}

func draw(_ shellName: String, top: Int, body: Int, dark: Int, ink: Int, buttons: Int, isDark: Bool, isClear: Bool) {
    let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.translateBy(x: 0, y: 1024); c.scaleBy(x: 1, y: -1)
    func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ v: Int) {
        c.setFillColor(red: Double(v >> 16 & 255)/255, green: Double(v >> 8 & 255)/255, blue: Double(v & 255)/255, alpha: 1)
        c.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)); c.fillPath()
    }
    func mix(_ a: Int, _ b: Int, _ t: Double) -> Int {
        [16, 8, 0].reduce(0) { $0 | Int(Double(a >> $1 & 255) * (1 - t) + Double(b >> $1 & 255) * t) << $1 }
    }
    let plastic = mix(top, body, 0.5)
    box(0, 0, 1024, 1024, 0, plastic)
    if isClear {
        // The electronics underneath, bolder than in the app so they read at icon size.
        let board = mix(plastic, dark, 0.45), track = mix(plastic, top, 0.8), chip = mix(plastic, 0x101014, 0.55), metal = mix(plastic, 0xFFFFFF, 0.55)
        box(36, 36, 952, 562, 60, board); box(36, 640, 952, 348, 60, board)
        c.setStrokeColor(red: Double(track >> 16 & 255)/255, green: Double(track >> 8 & 255)/255, blue: Double(track & 255)/255, alpha: 1)
        c.setLineWidth(9)
        for n in 0..<4 {
            let o = Double(n) * 26
            c.addLines(between: [CGPoint(x: 36, y: 90 + o), CGPoint(x: 100 - o * 0.4, y: 90 + o), CGPoint(x: 160 - o * 0.4, y: 150 + o), CGPoint(x: 160 - o * 0.4, y: 380 - o)]); c.strokePath()
            c.addLines(between: [CGPoint(x: 988, y: 250 + o), CGPoint(x: 930 + o * 0.4, y: 250 + o), CGPoint(x: 880 + o * 0.4, y: 300 + o), CGPoint(x: 880 + o * 0.4, y: 400)]); c.strokePath()
            c.addLines(between: [CGPoint(x: 400, y: 960 - o), CGPoint(x: 500, y: 960 - o), CGPoint(x: 560, y: 900 - o), CGPoint(x: 940, y: 900 - o)]); c.strokePath()
        }
        for y in stride(from: 680.0, to: 740, by: 26) { box(456, y, 128, 12, 2, metal) }
        box(470, 664, 100, 88, 8, chip)
    }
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
            box(127 + Double(column) * 22, 408 + Double(row) * 22, 22.5, 22.5, 0, isDark ? ink : buttons)
        }
    }
    box(0, 614, 1024, 10, 0, dark)             // hinge
    box(252, 660, 92, 276, 14, 0x2A2A2F); box(160, 752, 276, 92, 14, 0x2A2A2F)
    box(560, 762, 148, 148, 74, buttons); box(728, 690, 148, 148, 74, buttons)
    let set = "App/Assets.xcassets/AppIcon" + (shellName == "Pebble" ? "" : "-" + shellName) + ".appiconset"
    try! FileManager.default.createDirectory(atPath: set, withIntermediateDirectories: true)
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: set + "/icon.png"))
    try! #"{"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}"#
        .write(toFile: set + "/Contents.json", atomically: true, encoding: .utf8)
}
