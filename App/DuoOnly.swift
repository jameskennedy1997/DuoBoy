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
        VStack(spacing: 20) {
            PixelArt(rows: PixelArt.name).fill(Color(Retro.ink)).aspectRatio(35 / 9, contentMode: .fit).frame(maxWidth: 260)
                .accessibilityLabel("DuoBoy")
            Text("Made for iPhone Duo").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text("DuoBoy puts the game above the hinge and the buttons below it, so it only works on an iPhone that folds.")
                .multilineTextAlignment(.center)
        }
        .fontDesign(.monospaced)
        .foregroundStyle(Color(Retro.ink))
        .padding(32)
    }
}
