import SwiftUI

struct PlayerView: View {
    let game: Game
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var session: Session?
    @State private var problem: String?
    @State private var menu = false
    @State private var showingSlots = false
    @State private var restarting = false
    @State private var closed = false

    /// A running game and its sound.
    private final class Session {
        let core: GBCore
        let audio: AudioOutput
        init(_ core: GBCore) { self.core = core; audio = AudioOutput(core: core) }
        func run(_ on: Bool) {
            core.paused = !on
            on ? audio.start() : audio.stop()
        }
        deinit { audio.stop(); core.stop() }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let session {
                GeometryReader { outer in
                    FoldReader(isClosed: $closed) { fold in
                        if fold == nil {
                            game(session.core, fold: nil, safe: outer.safeAreaInsets)
                        } else {
                            FixedToHinge(display: .inner, fold: fold, safe: outer.safeAreaInsets) { game(session.core, fold: $0, safe: $1) }
                        }
                    }
                }
                if closed { LidView() }
            } else if let problem {
                ContentUnavailableView {
                    Label("Can't play this game", systemImage: "exclamationmark.triangle")
                } description: { Text(problem) } actions: { Button("Back to games") { dismiss() } }
            }
        }
        .statusBarHidden()
        .fontDesign(.monospaced)
        .tint(Color(Retro.berry))
        .preferredColorScheme(.dark)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .onAppear(perform: start)
        .onDisappear { session = nil; UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: phase) { updateRunning() }
        .onChange(of: menu) {
            if !menu { showingSlots = false }
            updateRunning()
        }
        .onChange(of: closed) { updateRunning() }
    }

    private func game(_ core: GBCore, fold: CGRect?, safe: EdgeInsets) -> some View {
        ZStack {
            Console(core: core, fold: fold, safe: safe, shell: Retro.plastic) { menu = true }
            if menu { menuCard(fold: fold) }
        }
    }

    /// Kept to one side of the hinge, like everything else.
    private func menuCard(fold: CGRect?) -> some View {
        GeometryReader { proxy in
            let all = CGRect(origin: .zero, size: proxy.size)
            let page = fold.map { $0.width >= $0.height
                ? CGRect(x: 0, y: 0, width: all.width, height: $0.minY)
                : CGRect(x: 0, y: 0, width: $0.minX, height: all.height) } ?? all
            Color.black.opacity(0.55).onTapGesture { menu = false }
            VStack(spacing: 12) {
                if showingSlots, let core = session?.core {
                    SlotList(game: game, core: core) { menu = false } onBack: { showingSlots = false }
                } else {
                    Text(game.name).font(.headline)
                    Text(session?.core.saveFailed == true
                         ? "Your progress couldn't be saved. Check your phone's storage."
                         : "You can quit any time. You'll carry on from here.")
                        .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button { menu = false } label: { Text("Keep playing").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                    Button { showingSlots = true } label: { Text("Save slots").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered).tint(Color(Retro.ink))
                    Button { restarting = true } label: { Text("Restart game").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered).tint(Color(Retro.ink))
                    Button { dismiss() } label: { Text("Quit to games").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered).tint(Color(Retro.ink))
                }
            }
            .controlSize(.large)
            .padding(20)
            .frame(maxWidth: showingSlots ? 400 : 320, maxHeight: showingSlots ? min(430, page.height - 24) : nil)
            .background(Color(Retro.shell), in: .rect(cornerRadius: 14))
            .environment(\.colorScheme, Retro.plastic.isDark ? .dark : .light)
            .position(x: page.midX, y: page.midY)
            .accessibilityAddTraits(.isModal)
            .confirmationDialog("Restart this game?", isPresented: $restarting, titleVisibility: .visible) {
                Button("Restart", role: .destructive, action: restart)
            } message: { Text("It will start from the title screen. You'll lose anything since you last saved inside the game.") }
        }
    }

    /// Back to the title screen, as if the console had been switched off and on.
    private func restart() {
        session?.core.stop()  // this writes the state, so it has to come before removing it
        session = nil
        try? FileManager.default.removeItem(at: Library.state(for: game))
        menu = false
        start()
    }

    private func start() {
        guard session == nil else { return }
        do {
            session = Session(try GBCore(rom: game.url, save: Library.save(for: game), state: Library.state(for: game)))
            updateRunning()
        } catch { problem = error.localizedDescription }
    }

    private func updateRunning() {
        // Games are only played with the phone open, so shutting it pauses.
        let on = phase == .active && !menu && !closed
        session?.run(on)
        UIApplication.shared.isIdleTimerDisabled = on
    }
}
