import SwiftUI

/// The outside of the console's lid, with the name running along the hinge, shown on the outer display while the phone is shut and the game is paused.
struct LidView: View {
    var body: some View {
        FixedToHinge(display: .outer) { _, _ in
            GeometryReader { proxy in
                ZStack {
                    ShellBody()
                    panel(dot: (proxy.size.width * 0.52 / 35).rounded(.down))
                        .padding(.horizontal, 28)
                        .padding(.top, 58)
                        .padding(.bottom, 72)  // clear of the camera
                    barrel.frame(maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Game paused. Open your phone to play.")
    }

    /// The raised middle of the lid, with the name pressed into it.
    private func panel(dot: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 36)
        return ZStack {
            shape.fill(LinearGradient(colors: [Color(Retro.shellTop), Color(Retro.shell)], startPoint: .top, endPoint: .bottom).opacity(Retro.plastic.isClear ? 0.45 : 1))
                .shadow(color: .white.opacity(Retro.plastic.isDark ? 0.25 : 0.7), radius: 1, x: -1.5, y: -1.5)
                .shadow(color: .black.opacity(0.35), radius: 4, x: 2, y: 4)
            pressed(PixelArt(rows: PixelArt.name)).frame(width: dot * 35, height: dot * 9)
            VStack {
                Spacer()
                HStack(spacing: 10) {
                    Circle().fill(Color(Retro.lampOn)).frame(width: 9, height: 9)
                    Text("Paused. Open to play.").font(.footnote.bold()).foregroundStyle(Color(Retro.ink))
                }
            }
            .padding(24)
        }
    }

    /// Dark at the top and lit along the bottom, so it looks sunk into the plastic.
    private func pressed(_ shape: some Shape) -> some View {
        shape.fill(Color(Retro.shellDark).shadow(.inner(color: .black.opacity(0.45), radius: 1.5, y: 2)))
            .shadow(color: .white.opacity(Retro.plastic.isDark ? 0.35 : 0.8), radius: 0, y: 1.5)
    }

    /// Three knuckles, rounded like a cylinder.
    private var barrel: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 6)
                    .fill(LinearGradient(colors: [Color(Retro.shellDark), Color(Retro.shellTop), Color(Retro.shellDark)], startPoint: .top, endPoint: .bottom))
                    .frame(maxWidth: i == 1 ? .infinity : 110)
            }
        }
        .frame(height: 34)
        .background(Color(Retro.pad))
    }
}
