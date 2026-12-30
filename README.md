# DuoBoy

Game Boy, Game Boy Color and Game Boy Advance for iPhone Duo: the game above the fold, the controls below. It also runs on iPhones without a fold.

- Carries on where you left off, with four save slots for each game
- Bluetooth controllers
- Twelve shells, from earthy plastics to see-through ones, each with its own app icon
- Close the phone and it pauses, with a lid to match

DuoBoy comes with no commercial games. Add `.gb`, `.gbc` and `.gba` files you have the right to use, from the app or the Files app.

## Build it

You need a Mac with Apple silicon, Xcode 27.1 or later (26 works, without the fold), and `brew install cmake xcodegen`.

```sh
git clone --recursive https://github.com/jameskennedy1997/DuoBoy.git
cd DuoBoy
xcodegen generate
open DuoBoy.xcodeproj
```

To run it on a phone, make a `Local.xcconfig` as described in `Config.xcconfig`. The first build also compiles mGBA, so it takes longer.

## Where things are

- `App/ConsoleLayout.swift`: where everything goes for each way of holding the phone
- `App/Fold.swift`: reads the hinge (needs the iOS 27.1 SDK or later; ignored on older ones)
- `App/Bridge/`: runs mGBA on its own thread, with sound, saves, save slots and carrying on where you left off
- `App/FixedToHinge.swift`: keeps the game and the lid the one way round, however the phone is turned
- `App/LidView.swift`: the closed screen
- `App/LibraryView.swift`: the shelf of games
- `App/Retro.swift`, `App/ShellBody.swift`: the shell colours, the see-through plastic and the colour picker
- `App/SlotList.swift`: save slots. Slot 0 is the moment before the last load, for undoing it
- `App/Gamepad.swift`: Bluetooth controllers
- `scripts/make-icon.swift`: draws the app icons from the shells in `App/Retro.swift`
- `project.yml`: generates the Xcode project: `xcodegen generate`
- `scripts/test-core.sh`: tests the emulator on the Mac with the cartridges in `TestROM/`

## Credits and licence

Emulation is by [mGBA](https://mgba.io) 0.11.0 (MPL-2.0), unmodified, in `Vendor/mgba`. mGBA includes inih (New BSD).

DuoBoy's own code is under the [Mozilla Public License 2.0](LICENSE).

DuoBoy is an independent project, not made, sponsored or approved by Nintendo or Apple. Game Boy is a trademark of Nintendo. iPhone is a trademark of Apple.
