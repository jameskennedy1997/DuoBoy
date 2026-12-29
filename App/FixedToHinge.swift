import SwiftUI

/// Draws its content one way round relative to the phone, as if printed on it, however the phone is turned.
/// (The Duo doesn't let apps stop its screens rotating, so this turns the content back.)
/// The half with the outer display is the lid. Closed, its hinge is at the top; lift it from the bottom edge and the game
/// is on the inside of it, with the controls below.
struct FixedToHinge<Content: View>: View {
    enum Display { case inner, outer }
    let display: Display
    /// In the screen's own coordinates, along with the safe area.
    var fold: CGRect?
    var safe = EdgeInsets()
    /// Gets the hinge and the safe area as they are for the content.
    @ViewBuilder let content: (CGRect?, EdgeInsets) -> Content
    @State private var way = WayUp()

    var body: some View {
        GeometryReader { proxy in
            let turn = turn, size = proxy.size, sideways = turn == 1 || turn == 3
            content(fold.map { moved($0, turn, in: size) }, moved(safe, turn))
                .frame(width: sideways ? size.height : size.width, height: sideways ? size.width : size.height)
                .rotationEffect(.degrees(Double(turn) * 90))
                .position(x: size.width / 2, y: size.height / 2)
        }
        .ignoresSafeArea()
    }

    /// Quarter turns clockwise.
    private var turn: Int {
        // Each step along here is the phone turned a quarter anticlockwise.
        let steps: [UIInterfaceOrientation] = [.portrait, .landscapeRight, .portraitUpsideDown, .landscapeLeft]
        guard let now = steps.firstIndex(of: way.orientation) else { return 0 }
        return ((display == .inner ? 2 : 3) - now + 4) % 4
    }

    private func moved(_ r: CGRect, _ turn: Int, in size: CGSize) -> CGRect {
        switch turn {
        case 1: CGRect(x: r.minY, y: size.width - r.maxX, width: r.height, height: r.width)
        case 2: CGRect(x: size.width - r.maxX, y: size.height - r.maxY, width: r.width, height: r.height)
        case 3: CGRect(x: size.height - r.maxY, y: r.minX, width: r.height, height: r.width)
        default: r
        }
    }

    private func moved(_ e: EdgeInsets, _ turn: Int) -> EdgeInsets {
        switch turn {
        case 1: EdgeInsets(top: e.trailing, leading: e.top, bottom: e.leading, trailing: e.bottom)
        case 2: EdgeInsets(top: e.bottom, leading: e.trailing, bottom: e.top, trailing: e.leading)
        case 3: EdgeInsets(top: e.leading, leading: e.bottom, bottom: e.trailing, trailing: e.top)
        default: e
        }
    }
}

/// Follows which way up the screen is, including half turns, which don't change its size.
@Observable private final class WayUp {
    private(set) var orientation = UIInterfaceOrientation.unknown
    @ObservationIgnored private var watch: NSKeyValueObservation?

    init() {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        orientation = scene.effectiveGeometry.interfaceOrientation
        watch = scene.observe(\.effectiveGeometry) { [weak self] scene, _ in
            let new = scene.effectiveGeometry.interfaceOrientation
            if self?.orientation != new { self?.orientation = new }
        }
    }
}
