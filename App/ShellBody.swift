import SwiftUI

/// Draws the console's plastic. See-through shells show a circuit board, chips and screws beneath a tint.
final class ShellBodyView: UIView {
    var shell = Retro.plastic { didSet { if shell != oldValue { setNeedsDisplay() } } }
    /// Keeps the two halves' electronics apart.
    var fold: CGRect? { didSet { if fold != oldValue { setNeedsDisplay() } } }
    /// Less to see underneath, for behind text.
    var isFaint = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
        isUserInteractionEnabled = false
        isOpaque = true
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext(), bounds.width > 0, bounds.height > 0 else { return }
        gradient(c, [Retro.rgb(shell.top), Retro.rgb(shell.body)], from: .zero, to: CGPoint(x: 0, y: bounds.maxY))
        guard shell.isClear else { return }
        var halves = [bounds]
        if let fold {
            halves = fold.width >= fold.height
                ? [CGRect(x: 0, y: 0, width: bounds.width, height: fold.minY), CGRect(x: 0, y: fold.maxY, width: bounds.width, height: bounds.maxY - fold.maxY)]
                : [CGRect(x: 0, y: 0, width: fold.minX, height: bounds.height), CGRect(x: fold.maxX, y: 0, width: bounds.maxX - fold.maxX, height: bounds.height)]
        }
        c.saveGState()
        c.setAlpha(isFaint ? 0.35 : 1)
        c.beginTransparencyLayer(auxiliaryInfo: nil)
        for (i, half) in halves.enumerated() { board(c, half, seed: UInt64(i + 1)) }
        if let fold { ribbon(c, fold) }
        c.endTransparencyLayer()
        c.restoreGState()
        // The plastic itself, over the top, and the light catching it.
        c.setFillColor(Retro.rgb(shell.body).withAlphaComponent(0.5).cgColor)
        c.fill(bounds)
        c.saveGState()
        let w = bounds.width, h = bounds.height
        c.move(to: CGPoint(x: w * 0.1, y: 0)); c.addLine(to: CGPoint(x: w * 0.5, y: 0))
        c.addLine(to: CGPoint(x: w * 0.5 - h * 0.35, y: h)); c.addLine(to: CGPoint(x: w * 0.1 - h * 0.35, y: h))
        c.clip()
        gradient(c, [UIColor(white: 1, alpha: 0.16), UIColor(white: 1, alpha: 0.02)], from: .zero, to: CGPoint(x: 0, y: h))
        c.restoreGState()
    }

    private func gradient(_ c: CGContext, _ colors: [UIColor], from: CGPoint, to: CGPoint) {
        guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors.map(\.cgColor) as CFArray, locations: nil) else { return }
        c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private func board(_ c: CGContext, _ half: CGRect, seed: UInt64) {
        let r = half.insetBy(dx: 14, dy: 14)
        guard r.width > 40, r.height > 40 else { return }
        var state = seed &* 0x9e3779b97f4a7c15
        func random(_ range: ClosedRange<CGFloat>) -> CGFloat {  // the same board every time
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return range.lowerBound + CGFloat(state % 1000) / 999 * (range.upperBound - range.lowerBound)
        }
        func box(_ b: CGRect, _ radius: CGFloat, _ color: UIColor) {
            c.setFillColor(color.cgColor)
            c.addPath(CGPath(roundedRect: b, cornerWidth: min(radius, b.width / 2), cornerHeight: min(radius, b.height / 2), transform: nil)); c.fillPath()
        }
        let copper = UIColor(red: 0.85, green: 0.72, blue: 0.42, alpha: 1), metal = UIColor(white: 0.8, alpha: 1)
        // Mostly the plastic's own colour, or the green would muddy it.
        box(r, 14, Retro.darker(shell.dark, 0.35))
        box(r, 14, UIColor(red: 0.1, green: 0.4, blue: 0.28, alpha: 0.22))
        c.saveGState()
        c.addPath(CGPath(roundedRect: r, cornerWidth: 14, cornerHeight: 14, transform: nil)); c.clip()

        // Bundles of tracks, each with one 45° bend.
        c.setStrokeColor(Retro.rgb(shell.top).withAlphaComponent(0.8).cgColor)
        c.setLineWidth(1.5)
        let bundles = max(4, Int(r.width * r.height / 16000))
        for _ in 0..<bundles {
            let x = random(r.minX...r.maxX), y = random(r.minY...r.maxY), run = random(40...160), slope = random(20...70), down: CGFloat = random(0...1) > 0.5 ? 1 : -1
            for n in 0..<Int(random(3...7)) {
                let o = CGFloat(n) * 5, end = CGPoint(x: x + run + slope + random(40...120), y: y + o + slope * down)
                c.move(to: CGPoint(x: x, y: y + o)); c.addLine(to: CGPoint(x: x + run - o * down * 0.41, y: y + o))
                c.addLine(to: CGPoint(x: x + run + slope - o * down * 0.41, y: end.y)); c.addLine(to: end); c.strokePath()
                box(CGRect(x: end.x - 2.5, y: end.y - 2.5, width: 5, height: 5), 2.5, copper)
            }
        }
        // Chips, with legs.
        for _ in 0..<max(2, Int(r.width * r.height / 45000)) {
            let w = random(46...88), h = random(34...60), b = CGRect(x: random(r.minX + 16...max(r.minX + 17, r.maxX - w - 16)), y: random(r.minY + 16...max(r.minY + 17, r.maxY - h - 16)), width: w, height: h)
            for x in stride(from: b.minX + 5, to: b.maxX - 6, by: 8) { box(CGRect(x: x, y: b.minY - 5, width: 4, height: h + 10), 1, metal) }
            box(b, 3, UIColor(white: 0.09, alpha: 1))
            box(CGRect(x: b.minX + 5, y: b.minY + 5, width: 5, height: 5), 2.5, UIColor(white: 0.35, alpha: 1))
        }
        // Little parts, in silver and tan.
        for n in 0..<bundles * 2 {
            let b = CGRect(x: random(r.minX...r.maxX), y: random(r.minY...r.maxY), width: 12, height: 6)
            box(b, 1, metal); box(b.insetBy(dx: 3, dy: 0), 0, n % 2 == 0 ? copper : UIColor(white: 0.15, alpha: 1))
        }
        c.restoreGState()
        for (x, y) in [(r.minX + 13, r.minY + 13), (r.maxX - 13, r.minY + 13), (r.minX + 13, r.maxY - 13), (r.maxX - 13, r.maxY - 13)] {
            box(CGRect(x: x - 7, y: y - 7, width: 14, height: 14), 7, metal)
            box(CGRect(x: x - 5, y: y - 1, width: 10, height: 2), 0, .darkGray); box(CGRect(x: x - 1, y: y - 5, width: 2, height: 10), 0, .darkGray)
        }
    }

    /// The flat cable that carries the picture across the hinge.
    private func ribbon(_ c: CGContext, _ fold: CGRect) {
        let flat = fold.width >= fold.height
        let r = flat ? CGRect(x: fold.midX - 45, y: fold.minY - 24, width: 90, height: fold.height + 48)
                     : CGRect(x: fold.minX - 24, y: fold.midY - 45, width: fold.width + 48, height: 90)
        c.setFillColor(UIColor(red: 0.8, green: 0.5, blue: 0.2, alpha: 1).cgColor); c.fill(r)
        c.setFillColor(UIColor(red: 0.55, green: 0.3, blue: 0.1, alpha: 1).cgColor)
        for i in stride(from: CGFloat(6), to: 88, by: 8) {
            c.fill(flat ? CGRect(x: r.minX + i, y: r.minY, width: 2, height: r.height) : CGRect(x: r.minX, y: r.minY + i, width: r.width, height: 2))
        }
    }
}

struct ShellBody: UIViewRepresentable {
    var shell = Retro.plastic
    var fold: CGRect?
    var isFaint = false
    func makeUIView(context: Context) -> ShellBodyView { ShellBodyView() }
    func updateUIView(_ v: ShellBodyView, context: Context) {
        v.isFaint = isFaint
        v.shell = shell
        v.fold = fold
    }
}

/// Swatches of every shell. Picking one changes the console straight away.
struct ShellPicker: View {
    @Environment(\.dismiss) private var dismiss
    private let choice = ShellChoice.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    group("Earthy", Shell.earthy)
                    group("See-through", Shell.seeThrough).padding(.top, 10)
                }
                .padding(20)
            }
            .navigationTitle("Console colour")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .fontDesign(.monospaced)
        .preferredColorScheme(.light)
        .tint(Color(Retro.stickerInk))
    }

    @ViewBuilder private func group(_ title: String, _ shells: [Shell]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96, maximum: 150), spacing: 14)], spacing: 16) {
                ForEach(shells) { swatch($0) }
            }
        }
    }

    private func swatch(_ shell: Shell) -> some View {
        let isPicked = choice.shell == shell
        return Button { choice.shell = shell } label: {
            VStack(spacing: 8) {
                ShellBody(shell: shell)
                    .overlay(alignment: .top) {
                        RoundedRectangle(cornerRadius: 4).fill(Color(Retro.bezel)).overlay { RoundedRectangle(cornerRadius: 2).fill(Color(Retro.lcd)).padding(6) }
                            .frame(height: 50).padding(10)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        HStack(spacing: 5) {
                            Circle().offset(y: 5); Circle().offset(y: -5)
                        }
                        .foregroundStyle(Color(Retro.rgb(shell.buttons))).frame(width: 41, height: 18).padding(14)
                    }
                    .overlay(alignment: .bottomLeading) {
                        ZStack { Rectangle().frame(width: 8, height: 24); Rectangle().frame(width: 24, height: 8) }
                            .foregroundStyle(Color(Retro.pad)).padding(12)
                    }
                    .frame(height: 118)
                    .clipShape(.rect(cornerRadius: 12))
                    .padding(4)
                    .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(isPicked ? Color(Retro.stickerInk) : .clear, lineWidth: 3) }
                Label(shell.name, systemImage: "checkmark").labelStyle(PickedLabel(isPicked: isPicked)).font(.footnote.bold())
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(shell.name)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private struct PickedLabel: LabelStyle {
        let isPicked: Bool
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 4) { if isPicked { configuration.icon }; configuration.title }
        }
    }
}
