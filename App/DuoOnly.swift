import SwiftUI

/// DuoBoy is only for phones that fold. The App Store can't filter by that, so other iPhones get an explanation instead.
struct DuoOnly<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var hasHinge = false
    @State private var hasWaited = false

    var body: some View {
        content
            .allowsHitTesting(hasHinge)
            .accessibilityHidden(!hasHinge)
            .overlay {
                if !hasHinge {
                    ZStack {
                        ShellBody().ignoresSafeArea()
                        if hasWaited { explanation }
                    }
                }
            }
            .onHingeChange { _, new in if new.hinge != nil { hasHinge = true } }
            .task {
                // The hinge is reported as the app opens. Only its absence needs a moment to be sure of.
                try? await Task.sleep(for: .seconds(1))
                hasWaited = true
            }
    }

    private var explanation: some View {
        VStack(spacing: 22) {
            CryingScreen().frame(maxWidth: 300)
            Text("No fold? No fun.").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text("DuoBoy is made for iPhone Duo, and your iPhone just won't bend for it.")
                .multilineTextAlignment(.center)
        }
        .fontDesign(.monospaced)
        .foregroundStyle(Color(Retro.ink))
        .padding(32)
    }
}

/// The games list's cheerful little screen, having a much worse day.
private struct CryingScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.15)) { time in
            // The tear wells up, runs down the face and drips off, over and over.
            let step = reduceMotion ? 4 : Int(time.date.timeIntervalSinceReferenceDate / 0.15) % 16
            Canvas { context, size in
                let dot = size.width / 24
                func draw(_ rows: [String], x: Int, y: Int, _ color: UIColor) {
                    let area = CGRect(x: CGFloat(x) * dot, y: CGFloat(y) * dot, width: CGFloat(rows[0].count) * dot, height: CGFloat(rows.count) * dot)
                    context.fill(PixelArt(rows: rows).path(in: area), with: .color(Color(color)))
                }
                draw(Self.face, x: 6, y: 3, Retro.lcdInk)
                draw(Self.tear, x: 14, y: 6 + max(0, step - 4), Retro.tear)
            }
        }
        .aspectRatio(24 / 15, contentMode: .fit)
        .background(Color(Retro.lcd))
        .clipShape(.rect(cornerRadius: 4))
        .padding(16)
        .background(Color(Retro.bezel), in: .rect(topLeadingRadius: 14, bottomLeadingRadius: 14, bottomTrailingRadius: 40, topTrailingRadius: 14))
        .accessibilityElement()
        .accessibilityLabel("A sad face with a tear running down it")
    }

    private static let face = ["..##....##..", "..##....##..", "..##....##..", "............", "............", "..########..", "..########..", "##........##", "##........##"]
    private static let tear = [".#.", "###", "###"]
}
