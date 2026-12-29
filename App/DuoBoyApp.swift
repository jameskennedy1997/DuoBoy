import SwiftUI

@main struct DuoBoyApp: App {
    @State private var library = Library()
    var body: some Scene {
        WindowGroup { LibraryView(library: library) }
    }
}
