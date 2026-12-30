import SwiftUI
import UniformTypeIdentifiers

/// The games, as a shelf of cartridges beneath a little DuoBoy screen.
/// The screen keeps to the lid and the cartridges to the base, like the console itself.
struct LibraryView: View {
    @Bindable var library: Library
    @Environment(\.scenePhase) private var phase
    @State private var importing = false
    @State private var playing: Game?
    @State private var removing: Game?
    @State private var closed = false
    @State private var coloring = false
    @State private var readingAbout = false

    var body: some View {
        GeometryReader { outer in
            FoldReader(isClosed: $closed) { fold in
                shelfAndScreen(size: CGSize(width: outer.size.width + outer.safeAreaInsets.leading + outer.safeAreaInsets.trailing,
                                            height: outer.size.height + outer.safeAreaInsets.top + outer.safeAreaInsets.bottom),
                               safe: outer.safeAreaInsets, fold: fold)
            }
        }
        .background { ShellBody(isFaint: true).ignoresSafeArea() }
        .preferredColorScheme(Retro.plastic.isDark ? .dark : .light)
        .sheet(isPresented: $coloring, onDismiss: { ShellChoice.shared.updateIcon() }) { ShellPicker() }
        .sheet(isPresented: $readingAbout) { AboutView() }
        .fontDesign(.monospaced)
        .tint(Color(Retro.berry))
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data],
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): library.add(urls)
            case .failure(let e): library.error = e.localizedDescription
            }
        }
        .onChange(of: phase, initial: true) {
            guard phase == .active else { return }
            library.refresh()  // files may have been added in the Files app
            if !coloring { ShellChoice.shared.updateIcon() }
        }
        .onOpenURL { library.add([$0]) }
        .fullScreenCover(item: $playing) { PlayerView(game: $0) }
        .confirmationDialog("Remove this game?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible, presenting: removing) { game in
            Button("Remove", role: .destructive) { library.remove(game) }
        } message: { Text("“\($0.name)” will be deleted from this phone. Its save is kept.") }
        .alert("Couldn't do that", isPresented: Binding(get: { library.error != nil }, set: { if !$0 { library.error = nil } })) {
        } message: { Text(library.error ?? "") }
        #if DEBUG
        .onAppear { if UserDefaults.standard.bool(forKey: "demo") { playing = Library.demo } }
        #endif
    }

    @ViewBuilder private func shelfAndScreen(size: CGSize, safe: EdgeInsets, fold: CGRect?) -> some View {
        let seam = Color(Retro.shellDark)
        if let fold, fold.width >= fold.height {
            VStack(spacing: 0) {
                screen.padding(.top, max(safe.top, 16)).padding([.horizontal, .bottom], 16).frame(height: fold.minY)
                seam.frame(height: 2).frame(height: fold.height)
                shelf(bottom: safe.bottom).frame(height: max(0, size.height - fold.maxY)).clipped()
            }
        } else if let fold {
            HStack(spacing: 0) {
                screen.frame(maxHeight: 420).padding(.leading, max(safe.leading, 16)).padding(.trailing, 16)
                    .frame(width: fold.minX)
                seam.frame(width: 2).frame(width: fold.width)
                shelf(top: safe.top, bottom: safe.bottom).padding(.trailing, safe.trailing)
                    .frame(width: max(0, size.width - fold.maxX))
            }
        } else if size.width > size.height {
            HStack(spacing: 0) {
                screen.frame(maxHeight: 300).padding(.leading, max(safe.leading, 16)).frame(width: size.width * 0.42)
                shelf(top: safe.top, bottom: safe.bottom).padding(.trailing, safe.trailing)
            }
        } else {
            VStack(spacing: 0) {
                screen.frame(height: min(210, size.height * 0.3)).padding(.top, max(safe.top, 16)).padding(.bottom, 16)
                    .padding(.leading, max(safe.leading, 16)).padding(.trailing, max(safe.trailing, 16))  // the closed Duo's clock is at the side
                seam.frame(height: 2)
                shelf(bottom: safe.bottom).clipped()
            }
        }
    }

    private var screen: some View {
        GreetingScreen(count: library.games.count, still: playing != nil)
    }

    private func shelf(top: CGFloat = 0, bottom: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    heading("Your games")
                    Spacer()
                    Button { coloring = true } label: {
                        Label("Colour", systemImage: "paintpalette.fill").font(.subheadline.bold())
                            .padding(.horizontal, 14).frame(height: 44)
                            .background(Color(Retro.shellDark).opacity(0.55), in: .capsule)
                    }
                    .foregroundStyle(Color(Retro.ink))
                    .accessibilityLabel("Console colour")
                }
                grid {
                    ForEach(library.games) { game in
                        cartridge(game, title: game.name)
                            .contextMenu { Button("Remove", systemImage: "trash", role: .destructive) { removing = game } }
                    }
                    Button { importing = true } label: { EmptySlot() }.buttonStyle(CartridgePress())
                }
                if library.games.isEmpty {
                    Text("Add .gb, .gbc and .gba files you've copied from your own cartridges.")
                        .font(.footnote).foregroundStyle(Color(Retro.ink))
                } else {
                    Text("Touch and hold a cartridge to remove it.").font(.footnote).foregroundStyle(Color(Retro.ink))
                }
                heading("Try it out").padding(.top, 8)
                grid {
                    if let demo = Library.demo { cartridge(demo, title: "Button test") }
                    if let demo = Library.advanceDemo { cartridge(demo, title: "Button test (Advance)") }
                }
                Button("About DuoBoy") { readingAbout = true }
                    .font(.subheadline.bold()).foregroundStyle(Color(Retro.ink)).frame(minHeight: 44)
            }
            .padding(20)
            .padding(.top, top)
            .padding(.bottom, bottom)
        }
        .refreshable { library.refresh() }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.headline).foregroundStyle(Color(Retro.ink)).accessibilityAddTraits(.isHeader)
    }

    private func grid(@ViewBuilder _ content: () -> some View) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 124, maximum: 180), spacing: 16)], alignment: .leading, spacing: 18, content: content)
    }

    private func cartridge(_ game: Game, title: String) -> some View {
        Button { playing = game } label: { Cartridge(title: title, kind: .init(game)) }
            .buttonStyle(CartridgePress())
            .accessibilityLabel(title)
            .accessibilityHint("Plays the game")
    }
}

/// Cartridges push in a little, as if clicking into the slot.
private struct CartridgePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .compositingGroup()  // one shadow for the whole cartridge
            .offset(y: configuration.isPressed ? 4 : 0)
            .shadow(color: .black.opacity(configuration.isPressed ? 0.1 : 0.3), radius: configuration.isPressed ? 1 : 3, y: configuration.isPressed ? 1 : 4)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

// MARK: The screen

private struct GreetingScreen: View {
    let count: Int
    /// Holds the animation while a game is covering this.
    let still: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Color(Retro.lampOn)).frame(width: 7, height: 7)
            GeometryReader { proxy in
                if still || reduceMotion { picture(proxy.size, tick: 1) } else {
                    TimelineView(.periodic(from: .now, by: 0.25)) { time in
                        picture(proxy.size, tick: Int(time.date.timeIntervalSinceReferenceDate * 4))
                    }
                }
            }
            .background { Rectangle().fill(Color(Retro.lcd)) }
            .clipShape(.rect(cornerRadius: 4))
            Color.clear.frame(width: 7, height: 7)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 9)
        .background(Color(Retro.bezel), in: .rect(topLeadingRadius: 14, bottomLeadingRadius: 14, bottomTrailingRadius: 40, topTrailingRadius: 14))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("DuoBoy. \(message)")
    }

    private var message: String {
        count == 0 ? "Add a game to start" : count == 1 ? "1 game. Pick a cartridge" : "\(count) games. Pick a cartridge"
    }

    private func picture(_ size: CGSize, tick: Int) -> some View {
        let dot = max(2, min(size.width * 0.8 / 35, size.height * 0.68 / 20).rounded(.down))
        return ZStack {
            VStack(spacing: dot * 2) {
                PixelArt(rows: tick % 16 == 0 ? Self.blink : Self.smile).fill(Color(Retro.lcdInk)).frame(width: dot * 12, height: dot * 8)
                PixelArt(rows: PixelArt.name).fill(Color(Retro.lcdInk)).frame(width: dot * 35, height: dot * 9)
                Text(message).font(.footnote.bold()).foregroundStyle(Color(Retro.lcdInk))
                    .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 8)
            }
            // The faint gaps between dots on an old display.
            Canvas { context, size in
                var lines = Path()
                for y in stride(from: 0, to: size.height, by: 3) { lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1)) }
                context.fill(lines, with: .color(Color(Retro.lcd).opacity(0.35)))
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private static let smile = ["..##....##..", "..##....##..", "..##....##..", "............", "##........##", "##........##", "..########..", "..########.."]
    private static let blink = ["............", "............", "..##....##..", "............", "##........##", "##........##", "..########..", "..########.."]
}

/// Fills a dot for every "#".
struct PixelArt: Shape {
    // Also drawn on the icon, by scripts/make-icon.swift.
    static let name = [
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

    let rows: [String]
    func path(in rect: CGRect) -> Path {
        let w = rect.width / CGFloat(rows.first?.count ?? 1), h = rect.height / CGFloat(rows.count)
        var path = Path()
        for (y, row) in rows.enumerated() {
            for (x, mark) in row.enumerated() where mark == "#" {
                // A hair over size, so no gaps show between neighbours.
                path.addRect(CGRect(x: rect.minX + CGFloat(x) * w, y: rect.minY + CGFloat(y) * h, width: w + 0.2, height: h + 0.2))
            }
        }
        return path
    }
}

// MARK: Cartridges

private struct Cartridge: View {
    enum Kind {
        case classic, color, advance
        init(_ game: Game) {
            self = switch game.url.pathExtension.lowercased() {
            case "gba": .advance
            case "gbc": .color
            default: .classic
            }
        }
        var body: Color { Color(self == .classic ? Retro.cartridge : self == .color ? Retro.cartridgeColor : Retro.cartridgeAdvance) }
        var mark: String { self == .classic ? "GB" : self == .color ? "GBC" : "GBA" }
    }
    let title: String
    let kind: Kind

    var body: some View {
        let art = StickerArt(title)
        VStack(spacing: 8) {
            // The grip, with the console it's for.
            HStack(spacing: 6) {
                ridges
                Text(kind.mark).font(.caption2.bold()).foregroundStyle(.white.opacity(0.9)).fixedSize()
                ridges
            }
            .frame(height: 14)
            VStack(spacing: 0) {
                PixelArt(rows: art.rows).fill(art.ink)
                    .aspectRatio(1, contentMode: .fit)
                    .padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { Rectangle().fill(art.paper) }
                Text(title).font(.caption.bold()).foregroundStyle(Color(Retro.stickerInk))
                    .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity).frame(height: 38)
                    .background { Rectangle().fill(Color(Retro.sticker)) }
            }
            .clipShape(.rect(cornerRadius: 5))
        }
        .padding(EdgeInsets(top: 8, leading: 10, bottom: 14, trailing: 10))
        .aspectRatio(0.88, contentMode: .fit)
        .background(kind.body, in: .rect(topLeadingRadius: 6, bottomLeadingRadius: 6, bottomTrailingRadius: 6, topTrailingRadius: 16))
        .contentShape(.rect)
    }

    private var ridges: some View {
        VStack(spacing: 3) { ForEach(0..<3, id: \.self) { _ in Capsule().fill(.black.opacity(0.22)).frame(height: 2) } }
    }
}

/// Where the next cartridge goes.
private struct EmptySlot: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "plus").font(.title.bold())
            Text("Add games").font(.caption.bold())
        }
        .foregroundStyle(Color(Retro.ink))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .aspectRatio(0.88, contentMode: .fit)
        .background(Color(Retro.shellTop), in: .rect(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(Retro.ink), style: .init(lineWidth: 2, dash: [7, 5])) }
        .contentShape(.rect)
    }
}

/// A pixel creature and colours made up from the game's name, so each game always gets the same one.
private struct StickerArt {
    let rows: [String]
    let paper, ink: Color

    init(_ name: String) {
        var seed = name.utf8.reduce(UInt64(0xcbf29ce484222325)) { ($0 ^ UInt64($1)) &* 0x100000001b3 }
        func next() -> UInt64 {
            seed &+= 0x9e3779b97f4a7c15
            var z = seed
            z = (z ^ z >> 30) &* 0xbf58476d1ce4e5b9
            z = (z ^ z >> 27) &* 0x94d049bb133111eb
            return z ^ z >> 31
        }
        let hue = Double(next() % 360) / 360
        paper = Color(hue: hue, saturation: 0.5, brightness: 0.88)
        ink = Color(hue: hue, saturation: 0.75, brightness: 0.3)
        // Half a creature, mirrored. The middle is mostly filled, and it always has eyes.
        let chance: [[UInt64]] = [[10, 45, 30, 20], [15, 50, 90, 100], [40, 100, 100, 100], [60, 100, 0, 100],
                                  [55, 100, 100, 100], [50, 60, 100, 75], [25, 55, 75, 25], [45, 60, 25, 10]]
        rows = chance.map { row in
            let half = String(row.map { next() % 100 < $0 ? Character("#") : "." })
            return half + String(half.reversed())
        }
    }
}
