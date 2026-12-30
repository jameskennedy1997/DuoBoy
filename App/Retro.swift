import SwiftUI

/// The plastic the console is made of.
struct Shell: Identifiable, Equatable {
    let name: String
    let top, body, dark, ink, buttons: UInt32
    /// Dark plastic, which needs light lettering.
    var isDark = false
    /// See-through, with the electronics showing.
    var isClear = false
    var id: String { name }

    static let earthy = [
        Shell(name: "Pebble", top: 0xD6D2C8, body: 0xC6C2B7, dark: 0xA5A196, ink: 0x3A3B4C, buttons: 0x9A1F55),
        Shell(name: "Sand", top: 0xE8D6B4, body: 0xDAC49D, dark: 0xB49C74, ink: 0x43351F, buttons: 0x9C4A28),
        Shell(name: "Clay", top: 0xD08D6A, body: 0xC07755, dark: 0x96553A, ink: 0x2E140A, buttons: 0x5B2A1C),
        Shell(name: "Moss", top: 0xA3A779, body: 0x8F9464, dark: 0x6B7046, ink: 0x20240D, buttons: 0x6B3419),
        Shell(name: "Pine", top: 0x5C7760, body: 0x4B6550, dark: 0x354A39, ink: 0xF0EBDC, buttons: 0xB2552A, isDark: true),
        Shell(name: "Walnut", top: 0x7A5A45, body: 0x67483A, dark: 0x4A3226, ink: 0xF3E6D3, buttons: 0xB2552A, isDark: true),
    ]
    static let seeThrough = [
        Shell(name: "Grape", top: 0x8E70CF, body: 0x7355B8, dark: 0x4B3488, ink: 0xFFFFFF, buttons: 0x33303F, isDark: true, isClear: true),
        Shell(name: "Ice", top: 0xB4DEF2, body: 0x8AC6E6, dark: 0x5794BA, ink: 0x0B2433, buttons: 0x1F5F8C, isClear: true),
        Shell(name: "Lime", top: 0xC4E38F, body: 0xA6D166, dark: 0x739F38, ink: 0x1B2B08, buttons: 0x3E6B12, isClear: true),
        Shell(name: "Cherry", top: 0xD0505F, body: 0xB83A4A, dark: 0x7F2230, ink: 0xFFFFFF, buttons: 0x3A2529, isDark: true, isClear: true),
        Shell(name: "Tangerine", top: 0xFFC283, body: 0xF8A552, dark: 0xC47425, ink: 0x3A1D02, buttons: 0x8A3F06, isClear: true),
        Shell(name: "Smoke", top: 0x74757D, body: 0x5A5B63, dark: 0x3B3C43, ink: 0xFFFFFF, buttons: 0xA3303F, isDark: true, isClear: true),
    ]
    static let all = earthy + seeThrough
}

/// The color in use, remembered between launches.
@Observable final class ShellChoice {
    static let shared = ShellChoice()
    var shell: Shell { didSet { UserDefaults.standard.set(shell.name, forKey: "shell") } }
    /// Gives the app the icon that matches. iOS tells the player when it changes.
    @MainActor func updateIcon() {
        let icon = shell == Shell.earthy[0] ? nil : "AppIcon-" + shell.name
        guard UIApplication.shared.supportsAlternateIcons, UIApplication.shared.alternateIconName != icon else { return }
        UIApplication.shared.setAlternateIconName(icon)
    }

    private init() {
        let name = UserDefaults.standard.string(forKey: "shell")
        shell = Shell.all.first { $0.name == name } ?? Shell.earthy[0]
    }
}

/// The console's colors. The ones that depend on the shell follow the player's choice.
enum Retro {
    static var plastic: Shell { ShellChoice.shared.shell }
    static var shellTop: UIColor { rgb(plastic.top) }
    static var shell: UIColor { rgb(plastic.body) }
    static var shellDark: UIColor { rgb(plastic.dark) }
    /// Lettering on the shell.
    static var ink: UIColor { rgb(plastic.ink) }
    /// A and B.
    static var berry: UIColor { rgb(plastic.buttons) }
    static var berryDown: UIColor { darker(plastic.buttons, 0.35) }
    static var pill: UIColor { darker(plastic.dark, 0.28) }
    static var pillDown: UIColor { darker(plastic.dark, 0.5) }

    static let bezel = rgb(0x54556A), bezelInk = rgb(0xC6C2B7), stickerInk = rgb(0x3A3B4C)
    static let pad = rgb(0x2A2A2F), padDown = rgb(0x55555E)
    static let lampOn = rgb(0xF23A3A), lampOff = rgb(0x5B2230)
    static let lcd = rgb(0x9BAA3C), lcdInk = rgb(0x33431C), tear = rgb(0x2F7FD6)
    static let cartridge = rgb(0x85837C), cartridgeColor = rgb(0x4B7A78), cartridgeAdvance = rgb(0x4A4672), sticker = rgb(0xF1ECDD)

    static func rgb(_ v: UInt32) -> UIColor { darker(v, 0) }
    static func darker(_ v: UInt32, _ amount: CGFloat) -> UIColor {
        let k = (1 - amount) / 255
        return UIColor(red: CGFloat(v >> 16 & 255) * k, green: CGFloat(v >> 8 & 255) * k, blue: CGFloat(v & 255) * k, alpha: 1)
    }
}
