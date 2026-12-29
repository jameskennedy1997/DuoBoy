import SwiftUI

/// Who made what, what happens to the player's data, and where the source is.
struct AboutView: View {
    static let source = URL(string: "https://github.com/jameskennedy1997/DuoBoy")!
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Privacy") {
                    Text("DuoBoy collects nothing and never goes online. Your games and saves stay on this phone, and in its backups if you make them. Deleting DuoBoy deletes them too.")
                }
                Section("Open source") {
                    Link("Source code and help", destination: Self.source)
                    Link("Privacy policy", destination: Self.source.appending(path: "blob/main/PRIVACY.md"))
                    NavigationLink("Licences") { Licences() }
                    Text("Emulation is by mGBA.")
                }
                Section {
                    Text("DuoBoy is an independent project. It isn't made, sponsored or approved by Nintendo or Apple. It comes with no commercial games; use only games you have the right to.")
                } footer: {
                    Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                }
            }
            .navigationTitle("About DuoBoy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .fontDesign(.monospaced)
        .preferredColorScheme(.light)
        .tint(Color(Retro.stickerInk))
    }

    private struct Licences: View {
        // In paragraphs, so only the ones on screen are laid out.
        private let paragraphs = Bundle.main.url(forResource: "Licences", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }?.components(separatedBy: "\n\n") ?? []
        var body: some View {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(paragraphs.indices, id: \.self) { Text(paragraphs[$0]).font(.caption) }
                }
                .padding(20)
            }
            .navigationTitle("Licences")
        }
    }
}
