import SwiftUI

/// Supplies the hinge's position and whether the phone is shut.
/// DUO_SDK is set by project.yml when building with the iOS 27.1 SDK or later, which introduced these APIs.
struct FoldReader<Content: View>: View {
    @Binding var isClosed: Bool
    @ViewBuilder let content: (CGRect?) -> Content

    var body: some View {
        GeometryReader { proxy in
            content(fold(proxy)).ignoresSafeArea()
        }
        .ignoresSafeArea()
        .modifier(HingeWatcher(isClosed: $isClosed))
    }

    private func fold(_ proxy: GeometryProxy) -> CGRect? {
        #if DEBUG
        // Lets the layout be checked on simulators without a hinge: -fold horizontal | vertical
        if let test = UserDefaults.standard.string(forKey: "fold") {
            let s = proxy.size
            return test == "horizontal" ? CGRect(x: 0, y: s.height / 2 - 20, width: s.width, height: 40)
                                        : CGRect(x: s.width / 2 - 20, y: 0, width: 40, height: s.height)
        }
        #endif
        #if DUO_SDK
        if #available(iOS 27.1, *) {
            // Included even when flat, so the picture never sits across the crease.
            return proxy.reservedRegions(kind: .division, options: .includeInactive).first?.frame
        }
        #endif
        return nil
    }
}

private struct HingeWatcher: ViewModifier {
    @Binding var isClosed: Bool
    func body(content: Content) -> some View {
        #if DUO_SDK
        if #available(iOS 27.1, *) {
            content.onHingeChange { _, new in isClosed = new.hinge?.status == .closed }
        } else { content }
        #else
        content
        #endif
    }
}
