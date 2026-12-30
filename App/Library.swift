import Foundation

struct Game: Identifiable, Hashable {
    let url: URL
    var id: URL { url }
    var name: String { url.deletingPathExtension().lastPathComponent }
}

/// Games live in Documents/Games and saves in Documents/Saves, both reachable from a computer over a cable.
@Observable final class Library {
    private(set) var games: [Game] = []
    var error: String?

    private static let documents = URL.documentsDirectory
    private static let gamesDir = documents.appending(path: "Games")
    private static let inbox = documents.appending(path: "Inbox")
    private static let savesDir = documents.appending(path: "Saves")
    private static let statesDir = URL.applicationSupportDirectory.appending(path: "States")
    private static let advanceSavesDir = savesDir.appending(path: "Advance")
    static let demo = Bundle.main.url(forResource: "Demo", withExtension: "gbc").map(Game.init)

    static let advanceDemo = Bundle.main.url(forResource: "DemoAdvance", withExtension: "gba").map(Game.init)

    static let extensions: Set = ["gb", "gbc", "gba"]

    init() {
        for d in [Self.gamesDir, Self.savesDir, Self.advanceSavesDir, Self.statesDir] {
            try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        }
        refresh()
    }

    /// Advance saves have their own folder, so a game that came out on both consoles can't overwrite the other's.
    static func save(for game: Game) -> URL {
        let dir = game.url.pathExtension.lowercased() == "gba" ? advanceSavesDir : savesDir
        return dir.appending(path: game.name + ".sav")
    }

    /// Where the game was when it was last left, so it can carry on from there.
    static func state(for game: Game) -> URL { statesDir.appending(path: game.url.lastPathComponent + ".state") }

    static let slotCount = 4
    /// Slot 0 is the moment before the last load.
    static func slot(_ n: Int, for game: Game) -> URL { statesDir.appending(path: game.url.lastPathComponent + ".slot\(n)") }

    func refresh() {
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.gamesDir, includingPropertiesForKeys: nil)) ?? []
        games = files.filter { Self.extensions.contains($0.pathExtension.lowercased()) }.map(Game.init)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func add(_ urls: [URL]) {
        for url in urls {
            guard Self.extensions.contains(url.pathExtension.lowercased()) else {
                error = "“\(url.lastPathComponent)” isn't a .gb, .gbc or .gba file. If it's a .zip, unzip it in Files first."
                continue
            }
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
                // Games opened from other apps arrive as a copy in the inbox, which is ours to clear.
                if url.deletingLastPathComponent().standardizedFileURL.path == Self.inbox.standardizedFileURL.path {
                    try? FileManager.default.removeItem(at: url)
                }
            }
            let target = Self.gamesDir.appending(path: url.lastPathComponent)
            if FileManager.default.fileExists(atPath: target.path) {
                error = "“\(url.lastPathComponent)” is already in your library."
                continue
            }
            do { try FileManager.default.copyItem(at: url, to: target) } catch { self.error = error.localizedDescription }
        }
        refresh()
    }

    /// Removes the game but keeps its save, so adding it again picks up where you left off.
    func remove(_ game: Game) {
        do { try FileManager.default.removeItem(at: game.url) } catch { self.error = error.localizedDescription }
        refresh()
    }
}
