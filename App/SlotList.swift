import SwiftUI

/// Moments the player chose to keep, each with a picture. Loading one first keeps the present moment, so it can be undone.
struct SlotList: View {
    let game: Game
    let core: GBCore
    let onLoaded: () -> Void
    let onBack: () -> Void
    @State private var replacing: Int?
    @State private var problem: String?
    @State private var saves = 0  // redraws the list after a save

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button("Back", systemImage: "chevron.left", action: onBack).labelStyle(.iconOnly).frame(width: 44, height: 44)
                Text("Save slots").font(.headline).frame(maxWidth: .infinity)
                Color.clear.frame(width: 44, height: 44)
            }
            .tint(Color(Retro.ink))
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(1...Library.slotCount, id: \.self) { row($0) }
                    if Slot(game, 0).date != nil {
                        Button { load(0) } label: { Label("Undo last load", systemImage: "arrow.uturn.backward").frame(maxWidth: .infinity) }
                            .buttonStyle(.bordered).tint(Color(Retro.ink))
                    }
                }
                .id(saves)
            }
            .scrollBounceBehavior(.basedOnSize)
            if let problem { Text(problem).font(.footnote) }
        }
    }

    private func row(_ n: Int) -> some View {
        let slot = Slot(game, n), date = slot.date
        return HStack(spacing: 10) {
            Group {
                if let picture = slot.picture { Image(uiImage: picture).resizable().interpolation(.none).scaledToFit() } else { Color.black.opacity(0.25) }
            }
            .frame(width: 66, height: 50).clipShape(.rect(cornerRadius: 4)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Slot \(n)").font(.subheadline.bold())
                Text(date.map { $0.formatted(.dateTime.day().month().hour().minute()) } ?? "Empty").font(.caption)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Save") { if date == nil { save(n) } else { replacing = n } }.buttonStyle(.bordered).tint(Color(Retro.ink)).accessibilityLabel("Save to slot \(n)")
                .confirmationDialog("Replace slot \(n)?", isPresented: Binding(get: { replacing == n }, set: { if !$0 { replacing = nil } }), titleVisibility: .visible) {
                    Button("Replace", role: .destructive) { save(n) }
                } message: { Text("What's saved there now will be lost.") }
            if date != nil { Button("Load") { load(n) }.buttonStyle(.borderedProminent).accessibilityLabel("Load slot \(n)") }
        }
        .font(.footnote.bold())
        .controlSize(.regular)
        .buttonBorderShape(.roundedRectangle(radius: 8))
        .foregroundStyle(Color(Retro.ink))
    }

    private func save(_ n: Int) {
        problem = Slot(game, n).save(from: core) ? nil : "That couldn't be saved. Check your phone's storage."
        saves += 1
    }

    private func load(_ n: Int) {
        // Undoing swaps the two, so it can itself be undone.
        let undo = Slot(game, 0), target = Slot(game, n)
        let wanted = target.data
        guard let wanted, undo.save(from: core), Slot.load(wanted, into: core) else {
            problem = "That slot couldn't be loaded. Your game hasn't changed."
            return
        }
        onLoaded()
    }
}

/// Slot 0 is the moment before the last load.
private struct Slot {
    let state: URL
    private var pictureFile: URL { state.appendingPathExtension("png") }

    init(_ game: Game, _ n: Int) { state = Library.slot(n, for: game) }

    var date: Date? { (try? FileManager.default.attributesOfItem(atPath: state.path))?[.modificationDate] as? Date }
    var picture: UIImage? { (try? Data(contentsOf: pictureFile)).flatMap(UIImage.init) }
    var data: Data? { try? Data(contentsOf: state) }

    func save(from core: GBCore) -> Bool {
        guard core.saveSlot(state) else { return false }
        try? FileManager.default.removeItem(at: pictureFile)
        var pixels = [UInt32](repeating: 0, count: 240 * 160), last: UInt64 = 0
        if core.copyScreen(&pixels, lastFrame: &last),
           let image = ConsoleView.image(pixels, width: Int(core.width), height: Int(core.height)) {
            try? UIImage(cgImage: image).pngData()?.write(to: pictureFile, options: .atomic)
        }
        return true
    }

    static func load(_ data: Data, into core: GBCore) -> Bool {
        let copy = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: copy) }
        guard (try? data.write(to: copy)) != nil else { return false }
        return core.loadSlot(copy)
    }
}
