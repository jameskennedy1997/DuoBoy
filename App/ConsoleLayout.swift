import CoreGraphics

/// Where everything goes, in the console view's coordinates.
struct ConsoleLayout: Equatable {
    enum Control: CaseIterable { case dpad, face, select, start, menu, left, right }

    var screen = CGRect.zero
    /// The dark frame around the picture.
    var bezel = CGRect.zero
    /// Speaker slots, where there's room for them. Only for show.
    var grille: CGRect?
    var controls: [Control: CGRect] = [:]

    private var aspect: CGFloat = 10 / 9
    private static let gap: CGFloat = 8
    private static let shoulder = CGSize(width: 130, height: 44)
    private static let pill = CGSize(width: 84, height: 40)
    private static let biggestPad: CGFloat = 230

    /// - Parameters:
    ///   - area: the usable area, inside the safe area.
    ///   - fold: the strip to keep clear at the hinge, if the display has one.
    ///   - advance: lay out a Game Boy Advance, with a wider picture and L and R.
    init(area: CGRect, fold: CGRect?, advance: Bool = false) {
        if advance { aspect = 3 / 2 }
        let area = area.insetBy(dx: Self.gap, dy: Self.gap)
        if let fold, fold.width >= fold.height, fold.minY > area.minY, fold.maxY < area.maxY {
            // Clamshell: the game on the lid, the controls on the base.
            placeScreen(in: area.upTo(y: fold.minY - Self.gap))
            placeControls(in: area.from(y: fold.maxY + Self.gap), shoulders: advance, atTop: true)
        } else if let fold, fold.height > fold.width, fold.minX > area.minX, fold.maxX < area.maxX {
            // Open like a book: the game on the left page, the controls on the right.
            placeScreen(in: area.upTo(x: fold.minX - Self.gap))
            placeControls(in: area.from(x: fold.maxX + Self.gap), shoulders: advance)
        } else if area.height >= area.width {
            // Closed, or an ordinary phone held upright.
            // The Advance's shorter picture leaves room for the extra row.
            let base = advance ? min(area.height * 0.52, 392) : min(area.height * 0.45, 340)
            placeScreen(in: area.upTo(y: area.maxY - base - Self.gap))
            placeControls(in: area.from(y: area.maxY - base), shoulders: advance)
        } else {
            // Ordinary phone on its side: controls either side of the game.
            let column = min(max(150, (area.width - area.height * aspect) / 2 - Self.gap), Self.biggestPad)
            placeScreen(in: area.insetBy(dx: column + Self.gap, dy: 0))
            let pad = min(column, area.height - 2 * (Self.pill.height + Self.gap) - 44)
            for (left, x) in [(true, area.minX), (false, area.maxX - column)] {
                controls[left ? .dpad : .face] =
                    CGRect(x: x + (column - pad) / 2, y: area.midY - pad / 2, width: pad, height: pad)
                controls[left ? .select : .start] =
                    CGRect(origin: CGPoint(x: x + (column - Self.pill.width) / 2, y: area.maxY - Self.pill.height), size: Self.pill)
            }
            controls[.menu] = CGRect(x: area.minX, y: area.minY, width: 44, height: 44)
            if advance {
                let width = min(Self.shoulder.width, column - 44 - Self.gap)
                controls[.left] = CGRect(x: area.minX + column - width, y: area.minY, width: width, height: 44)
                controls[.right] = CGRect(x: area.maxX - width, y: area.minY, width: width, height: 44)
            }
        }
    }

    private mutating func placeScreen(in r: CGRect) {
        // The frame is deeper along the bottom, where the name goes.
        let edge = min(22, max(10, r.width * 0.045)), foot = edge + 10
        let w = max(0, min(r.width - 2 * edge, (r.height - edge - foot) * aspect)), h = w / aspect
        bezel = CGRect(x: r.midX - w / 2 - edge, y: r.midY - (h + edge + foot) / 2, width: w + 2 * edge, height: h + edge + foot)
        screen = CGRect(x: bezel.minX + edge, y: bezel.minY + edge, width: w, height: h)
    }

    /// - Parameter atTop: put L and R at the very top, just under the hinge, rather than close to the other buttons.
    private mutating func placeControls(in whole: CGRect, shoulders: Bool, atTop: Bool = false) {
        let r = shoulders ? whole.from(y: whole.minY + Self.shoulder.height + Self.gap) : whole
        // The menu shares the bottom row with Select and Start, so it never covers the picture.
        let bottom = r.maxY - Self.pill.height
        let room = bottom - Self.gap - r.minY
        let pad = min((r.width - 3 * Self.gap) / 2, room, Self.biggestPad)
        // Leave thumbs a margin when there is width to spare.
        let inset = min(28, max(0, (r.width - 2 * pad) / 4))
        let y = r.minY + (room - pad) / 2
        controls[.dpad] = CGRect(x: r.minX + inset, y: y, width: pad, height: pad)
        controls[.face] = CGRect(x: r.maxX - pad - inset, y: y, width: pad, height: pad)
        if shoulders {
            let width = min(Self.shoulder.width, pad)
            let top = atTop ? whole.minY : y - Self.gap - Self.shoulder.height
            controls[.left] = CGRect(x: r.minX + inset, y: top, width: width, height: Self.shoulder.height)
            controls[.right] = CGRect(x: r.maxX - inset - width, y: top, width: width, height: Self.shoulder.height)
        }
        let pill = CGSize(width: min(Self.pill.width, r.width / 2 - 44 - Self.gap - 6), height: Self.pill.height)
        controls[.select] = CGRect(origin: CGPoint(x: r.midX - pill.width - 6, y: bottom), size: pill)
        controls[.start] = CGRect(origin: CGPoint(x: r.midX + 6, y: bottom), size: pill)
        controls[.menu] = CGRect(x: r.minX, y: r.maxY - 44, width: 44, height: 44)
        let slots = CGRect(x: r.maxX - inset - 76, y: bottom - 6, width: 76, height: 46)
        if slots.minX > r.midX + 6 + pill.width + 16 { grille = slots }
    }
}

private extension CGRect {
    func upTo(y: CGFloat) -> CGRect { CGRect(x: minX, y: minY, width: width, height: max(0, y - minY)) }
    func from(y: CGFloat) -> CGRect { CGRect(x: minX, y: y, width: width, height: max(0, maxY - y)) }
    func upTo(x: CGFloat) -> CGRect { CGRect(x: minX, y: minY, width: max(0, x - minX), height: height) }
    func from(x: CGFloat) -> CGRect { CGRect(x: x, y: minY, width: max(0, maxX - x), height: height) }
}
