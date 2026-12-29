import GameController

/// Buttons held on any connected controller.
enum Gamepad {
    static func keys() -> GBKeys {
        GCController.controllers().compactMap(\.extendedGamepad).reduce(into: GBKeys()) { $0.formUnion(keys(on: $1)) }
    }

    /// Goes by where the buttons are, not their letters: on the console A is on the right and B is below and left of it.
    static func keys(on pad: GCExtendedGamepad) -> GBKeys {
        var keys: GBKeys = []
        func hold(_ key: GBKeys, _ isHeld: Bool) { if isHeld { keys.insert(key) } }
        let stick = pad.leftThumbstick, far: Float = 0.5
        hold(.up, pad.dpad.up.isPressed || stick.yAxis.value > far)
        hold(.down, pad.dpad.down.isPressed || stick.yAxis.value < -far)
        hold(.left, pad.dpad.left.isPressed || stick.xAxis.value < -far)
        hold(.right, pad.dpad.right.isPressed || stick.xAxis.value > far)
        hold(.A, pad.buttonB.isPressed || pad.buttonY.isPressed)
        hold(.B, pad.buttonA.isPressed || pad.buttonX.isPressed)
        hold(.L, pad.leftShoulder.isPressed || pad.leftTrigger.value > far)
        hold(.R, pad.rightShoulder.isPressed || pad.rightTrigger.value > far)
        hold(.start, pad.buttonMenu.isPressed)
        hold(.select, pad.buttonOptions?.isPressed ?? false)
        return keys
    }
}
