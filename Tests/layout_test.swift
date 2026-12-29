import CoreGraphics
@main enum LayoutTest { static func main() {
    var bad = 0, n = 0, smallest = CGFloat.infinity
    func check(_ size: CGSize, _ fold: CGRect?, _ name: String) {
        for advance in [false, true] {
        n += 1
        let area = CGRect(origin: .zero, size: size).insetBy(dx: 0, dy: 20)
        let l = ConsoleLayout(area: area, fold: fold, advance: advance)
        let rects = l.controls.map { ("\($0.key)", $0.value) } + [("bezel", l.bezel)] + (l.grille.map { [("grille", $0)] } ?? [])
        var why: [String] = []
        for (a, r) in rects {
            if !area.insetBy(dx: -0.5, dy: -0.5).contains(r) { why.append("\(a) off screen") }
            if let fold, r.intersects(fold) { why.append("\(a) on fold") }
            if r.width < 28 || r.height < 28 { why.append("\(a) too small") }
        }
        for i in rects.indices { for j in rects.indices where j > i {
            if rects[i].1.insetBy(dx: 0.5, dy: 0.5).intersects(rects[j].1) { why.append("\(rects[i].0) over \(rects[j].0)") }
        } }
        if !l.bezel.contains(l.screen) { why.append("picture outside frame") }
        if abs(l.screen.width / l.screen.height - (advance ? 1.5 : 10 / 9)) > 0.01 { why.append("picture stretched") }
        if (l.controls[.left] != nil) != advance || (l.controls[.right] != nil) != advance { why.append("L and R") }
        smallest = min(smallest, l.screen.width)
        if !why.isEmpty { bad += 1; if bad < 15 { print("FAIL", name, advance, size, why) } }
        }
    }
    for w in stride(from: 360.0, through: 1100, by: 20) { for h in stride(from: 360.0, through: 1100, by: 20) {
        let s = CGSize(width: w, height: h)
        if max(w, h) >= 640 { check(s, nil, "plain") }
        if min(w, h) >= 560 {
            check(s, CGRect(x: 0, y: h/2 - 20, width: w, height: 40), "horizontal")
            check(s, CGRect(x: w/2 - 20, y: 0, width: 40, height: h), "vertical")
        }
    } }
    print(bad == 0 ? "PASS" : "FAIL", "\(n) layouts, \(bad) bad; narrowest picture \(smallest)")
} }
