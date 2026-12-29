import SwiftUI
import UIKit
import GameController

extension GBKeys: @retroactive Hashable {}

/// Draws the Game Boy's screen and controls, and turns touches into button presses.
final class ConsoleView: UIView {
    var core: GBCore? {
        didSet {
            lastFrame = 0
            releaseAll()
            for (keys, view) in buttons where keys == .L || keys == .R { view.isHidden = core?.isAdvance != true }
            setNeedsLayout()
        }
    }
    var fold: CGRect? { didSet { if fold != oldValue { setNeedsLayout() } } }
    /// Passed in, because UIKit can't work it out for a view that's been turned.
    var safe = UIEdgeInsets.zero { didSet { if safe != oldValue { setNeedsLayout() } } }
    var onMenu: () -> Void = {}

    /// The plastic. Setting it repaints everything that matches.
    var shell = Retro.plastic { didSet { if shell != oldValue { paint() } } }

    private let plastic = ShellBodyView()
    private var plan = ConsoleLayout(area: .zero, fold: nil)
    private let screenLayer = CALayer()
    private let bezelLayer = CALayer()
    private let lamp = CALayer()
    private let seam = CALayer()
    private let grille = CAShapeLayer()
    private let cross = CAShapeLayer()
    private let badge = UILabel()
    private var buttons: [(keys: GBKeys, view: ButtonView)] = []
    private let menu = UIButton(type: .system)
    private var link: CADisplayLink?
    private var lastFrame: UInt64 = 0
    private var lit = false
    private var pixels = [UInt32](repeating: 0, count: 240 * 160)
    private let haptics = UIImpactFeedbackGenerator(style: .light)

    private enum Grab { case dpad, face, button(GBKeys) }
    private var grabs: [UITouch: Grab] = [:]
    private var held: [UITouch: GBKeys] = [:]
    private var padKeys: GBKeys = []
    private var padLeft: NSObjectProtocol?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(plastic)
        isMultipleTouchEnabled = true
        screenLayer.magnificationFilter = .nearest
        screenLayer.backgroundColor = UIColor.black.cgColor
        screenLayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        bezelLayer.backgroundColor = Retro.bezel.cgColor
        lamp.backgroundColor = Retro.lampOff.cgColor
        lamp.cornerRadius = 3.5
        grille.lineWidth = 5
        grille.lineCap = .round
        cross.fillColor = Retro.pad.cgColor
        cross.shadowOpacity = 0.35
        cross.shadowRadius = 2
        cross.shadowOffset = CGSize(width: 0, height: 2)
        for l in [seam, grille, bezelLayer, screenLayer, lamp, cross] { layer.addSublayer(l) }
        badge.text = "DuoBoy"
        badge.font = .italicSystemFont(ofSize: 13).bold
        badge.textColor = Retro.bezelInk
        badge.textAlignment = .center
        badge.isAccessibilityElement = false
        addSubview(badge)
        let specs: [(GBKeys, String, String)] = [
            (.up, "▲", "Up"), (.down, "▼", "Down"), (.left, "◀︎", "Left"), (.right, "▶︎", "Right"),
            (.A, "A", "A"), (.B, "B", "B"), (.select, "SELECT", "Select"), (.start, "START", "Start"),
            (.L, "L", "L"), (.R, "R", "R"),
        ]
        for (keys, title, name) in specs {
            let look: ButtonView.Look = keys == .A || keys == .B ? .round : keys == .select || keys == .start ? .pill
                : keys == .L || keys == .R ? .shoulder : .arm
            let v = ButtonView(title: title, name: name, look: look)
            v.onAccessibilityPress = { [weak self] in self?.tap(keys) }
            v.isHidden = look == .shoulder
            addSubview(v)
            buttons.append((keys, v))
        }
        menu.setImage(UIImage(systemName: "line.3.horizontal"), for: .normal)
        menu.layer.cornerRadius = 22
        menu.accessibilityLabel = "Game menu"
        menu.addAction(UIAction { [weak self] _ in self?.onMenu() }, for: .touchUpInside)
        addSubview(menu)
        paint()
        // Whoever was playing has lost their buttons, so stop for them.
        padLeft = NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            if self?.core?.paused == false { self?.onMenu() }
        }
    }

    private func paint() {
        plastic.shell = shell
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        seam.backgroundColor = Retro.shellDark.cgColor
        grille.strokeColor = Retro.shellDark.cgColor
        CATransaction.commit()
        menu.tintColor = Retro.ink
        menu.backgroundColor = Retro.shellDark.withAlphaComponent(0.55)
        for (_, view) in buttons { view.paint() }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        // The proxy keeps the display link from retaining this view.
        let l = CADisplayLink(target: LinkProxy(self), selector: #selector(LinkProxy.tick))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 60)
        l.add(to: .main, forMode: .common)
        link = l
    }
    deinit {
        link?.invalidate()
        if let padLeft { NotificationCenter.default.removeObserver(padLeft) }
    }

    // MARK: Drawing

    fileprivate func drawFrame() {
        let pad = Gamepad.keys()
        if pad != padKeys {
            padKeys = pad
            sendKeys(touched: false)
        }
        let on = core?.paused == false
        if on != lit {
            lit = on
            lamp.backgroundColor = (on ? Retro.lampOn : Retro.lampOff).cgColor
        }
        guard let core, core.copyScreen(&pixels, lastFrame: &lastFrame) else { return }
        screenLayer.contents = Self.image(pixels, width: Int(core.width), height: Int(core.height))
    }

    static func image(_ pixels: [UInt32], width: Int, height: Int) -> CGImage? {
        let data = pixels.withUnsafeBytes { Data($0.prefix(width * height * 4)) }
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    // MARK: Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        let new = ConsoleLayout(area: bounds.inset(by: safe), fold: fold, advance: core?.isAdvance == true)
        // A finger held through a fold would otherwise stay pressed on a button that has moved.
        if new != plan { releaseAll() }
        plan = new
        plastic.fold = fold
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        screenLayer.frame = plan.screen
        drawBody()
        CATransaction.commit()
        // Move with the body at once, rather than sliding after it when the phone folds or turns.
        UIView.performWithoutAnimation {
            plastic.frame = bounds
            menu.frame = plan.controls[.menu] ?? .zero
            for (keys, view) in buttons {
                view.frame = frame(of: keys)
                view.layoutIfNeeded()
            }
        }
    }

    private func drawBody() {
        let b = plan.bezel, edge = plan.screen.minX - b.minX
        bezelLayer.frame = b
        bezelLayer.cornerRadius = min(14, edge)
        lamp.frame = CGRect(x: b.minX + edge / 2 - 3.5, y: b.minY + b.height * 0.36, width: 7, height: 7)
        badge.frame = CGRect(x: b.minX, y: plan.screen.maxY, width: b.width, height: b.maxY - plan.screen.maxY)

        // A line along the hinge, so the two halves look like a lid and a base.
        if let fold {
            seam.frame = fold.width >= fold.height ? CGRect(x: 0, y: fold.midY - 1, width: bounds.width, height: 2)
                                                   : CGRect(x: fold.midX - 1, y: 0, width: 2, height: bounds.height)
        }
        seam.isHidden = fold == nil

        let slots = UIBezierPath()
        if let g = plan.grille {
            for i in 0..<5 {
                let x = g.minX + 3 + CGFloat(i) * 13
                slots.move(to: CGPoint(x: x, y: g.maxY - 3))
                slots.addLine(to: CGPoint(x: x + 17, y: g.minY + 3))
            }
        }
        grille.path = slots.cgPath

        let pad = plan.controls[.dpad] ?? .zero, s = pad.width / 3, r = pad.width * 0.04
        let upright = CGPath(roundedRect: CGRect(x: pad.minX + s, y: pad.minY, width: s, height: pad.height), cornerWidth: r, cornerHeight: r, transform: nil)
        let across = CGPath(roundedRect: CGRect(x: pad.minX, y: pad.minY + s, width: pad.width, height: s), cornerWidth: r, cornerHeight: r, transform: nil)
        cross.path = upright.union(across)
        cross.shadowPath = cross.path
    }

    private func frame(of keys: GBKeys) -> CGRect {
        switch keys {
        case .select: return plan.controls[.select] ?? .zero
        case .start: return plan.controls[.start] ?? .zero
        case .L: return plan.controls[.left] ?? .zero
        case .R: return plan.controls[.right] ?? .zero
        default: break
        }
        if keys == .A || keys == .B {
            // B low on the left and A high on the right, as on the real thing.
            let pad = plan.controls[.face] ?? .zero, s = pad.width * 0.46
            return keys == .A ? CGRect(x: pad.maxX - s, y: pad.minY + pad.height * 0.12, width: s, height: s)
                              : CGRect(x: pad.minX, y: pad.maxY - s - pad.height * 0.12, width: s, height: s)
        }
        let pad = plan.controls[.dpad] ?? .zero
        let s = pad.width / 3
        let cell: (CGFloat, CGFloat) = switch keys {
        case .up: (1, 0)
        case .down: (1, 2)
        case .left: (0, 1)
        default: (2, 1)
        }
        return CGRect(x: pad.minX + cell.0 * s, y: pad.minY + cell.1 * s, width: s, height: s)
    }

    // MARK: Input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            if hit(.dpad, p) { grabs[t] = .dpad
            } else if hit(.face, p) { grabs[t] = .face
            } else if hit(.select, p) { grabs[t] = .button(.select)
            } else if hit(.start, p) { grabs[t] = .button(.start)
            } else if hit(.left, p) { grabs[t] = .button(.L)
            } else if hit(.right, p) { grabs[t] = .button(.R) }
        }
        update(touches)
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { update(touches) }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }

    private func hit(_ c: ConsoleLayout.Control, _ p: CGPoint) -> Bool {
        plan.controls[c]?.insetBy(dx: -6, dy: -6).contains(p) ?? false
    }

    private func update(_ touches: Set<UITouch>) {
        for t in touches {
            let p = t.location(in: self)
            switch grabs[t] {
            case .dpad: held[t] = direction(p)
            case .face: held[t] = face(p)
            case .button(let k): held[t] = k
            case nil: break
            }
        }
        sendKeys()
    }

    /// Eight directions, so sliding a thumb gives diagonals.
    private func direction(_ p: CGPoint) -> GBKeys {
        guard let r = plan.controls[.dpad] else { return [] }
        let x = p.x - r.midX, y = p.y - r.midY, d = hypot(x, y)
        guard d > r.width * 0.1 else { return [] }
        var k: GBKeys = []
        let diagonal = 0.42  // a little above sin 22.5°, which favours the straight directions
        if x / d > diagonal { k.insert(.right) } else if x / d < -diagonal { k.insert(.left) }
        if y / d > diagonal { k.insert(.down) } else if y / d < -diagonal { k.insert(.up) }
        return k
    }

    /// One thumb can roll between A and B, or rest across both, like holding run while jumping.
    private func face(_ p: CGPoint) -> GBKeys {
        let a = frame(of: .A), b = frame(of: .B)
        let toA = hypot(p.x - a.midX, p.y - a.midY), toB = hypot(p.x - b.midX, p.y - b.midY)
        if abs(toA - toB) < a.width * 0.2 { return [.A, .B] }
        return toA < toB ? .A : .B
    }

    private func end(_ touches: Set<UITouch>) {
        for t in touches {
            grabs[t] = nil
            held[t] = nil
        }
        sendKeys()
    }

    func releaseAll() {
        grabs = [:]
        held = [:]
        sendKeys()
    }

    private func sendKeys(touched: Bool = true) {
        let keys = held.values.reduce(into: padKeys) { $0.formUnion($1) }
        guard let core else { return }
        if touched, !keys.subtracting(core.pressedKeys).isEmpty { haptics.impactOccurred() }
        core.pressedKeys = keys
        for (k, view) in buttons { view.isPressed = keys.contains(k) }
    }

    private func tap(_ keys: GBKeys) {
        core?.pressedKeys.insert(keys)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.sendKeys() }
    }
}

private final class LinkProxy {
    weak var view: ConsoleView?
    init(_ view: ConsoleView) { self.view = view }
    @objc func tick() { view?.drawFrame() }
}

private final class ButtonView: UIView {
    enum Look { case arm, round, pill, shoulder }
    var onAccessibilityPress: () -> Void = {}
    var isPressed = false { didSet { if isPressed != oldValue { paint() } } }
    private let look: Look
    private let label = UILabel()

    init(title: String, name: String, look: Look) {
        self.look = look
        super.init(frame: .zero)
        isUserInteractionEnabled = false  // ConsoleView handles touches, so thumbs can slide between buttons
        label.text = title
        label.textAlignment = .center
        switch look {
        case .arm:
            label.font = .systemFont(ofSize: 15)
            label.textColor = UIColor(white: 1, alpha: 0.4)
        case .round:
            label.font = .systemFont(ofSize: 24, weight: .bold)
            label.textColor = UIColor(white: 1, alpha: 0.85)
        case .pill:
            label.font = .systemFont(ofSize: 12, weight: .bold)
            label.textColor = .white
        case .shoulder:
            label.font = .systemFont(ofSize: 18, weight: .bold)
            label.textColor = .white
        }
        if look != .arm {
            layer.shadowOpacity = 0.35
            layer.shadowRadius = 2
            layer.shadowOffset = CGSize(width: 0, height: 2)
        }
        paint()
        addSubview(label)
        isAccessibilityElement = true
        accessibilityLabel = name
        accessibilityTraits = .button
    }
    func paint() {
        switch look {
        case .arm: backgroundColor = isPressed ? Retro.padDown : .clear
        case .round: backgroundColor = isPressed ? Retro.berryDown : Retro.berry
        case .pill, .shoulder: backgroundColor = isPressed ? Retro.pillDown : Retro.pill
        }
        // Pressed buttons sink into the body.
        if look != .arm { layer.shadowOpacity = isPressed ? 0 : 0.35 }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        label.frame = bounds
        layer.cornerRadius = switch look {
        case .arm: bounds.width * 0.12
        case .shoulder: 12
        case .round, .pill: min(bounds.width, bounds.height) / 2
        }
    }
    override func accessibilityActivate() -> Bool { onAccessibilityPress(); return true }
}

struct Console: UIViewRepresentable {
    let core: GBCore
    let fold: CGRect?
    let safe: EdgeInsets
    let shell: Shell
    let onMenu: () -> Void
    func makeUIView(context: Context) -> ConsoleView { ConsoleView() }
    func updateUIView(_ v: ConsoleView, context: Context) {
        if v.core !== core { v.core = core }
        v.fold = fold
        v.safe = UIEdgeInsets(top: safe.top, left: safe.leading, bottom: safe.bottom, right: safe.trailing)
        v.shell = shell
        v.onMenu = onMenu
    }
}

private extension UIFont {
    var bold: UIFont {
        fontDescriptor.withSymbolicTraits([.traitBold, .traitItalic]).map { UIFont(descriptor: $0, size: 0) } ?? self
    }
}
