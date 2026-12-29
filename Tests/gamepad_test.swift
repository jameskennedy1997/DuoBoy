import GameController
@main enum GamepadTest { static func main() {
    let pad = GCController.withExtendedGamepad().extendedGamepad!
    var bad = 0
    func check(_ what: String, _ want: GBKeys, _ press: () -> Void) {
        for b in pad.allButtons { b.setValue(0) }
        pad.dpad.setValueForXAxis(0, yAxis: 0); pad.leftThumbstick.setValueForXAxis(0, yAxis: 0)
        press()
        let got = Gamepad.keys(on: pad)
        if got != want { bad += 1; print("FAIL", what, got.rawValue, want.rawValue) }
    }
    check("nothing", []) {}
    check("right button", .A) { pad.buttonB.setValue(1) }
    check("bottom button", .B) { pad.buttonA.setValue(1) }
    check("left button", .B) { pad.buttonX.setValue(1) }
    check("top button", .A) { pad.buttonY.setValue(1) }
    check("left shoulder", .L) { pad.leftShoulder.setValue(1) }
    check("left trigger", .L) { pad.leftTrigger.setValue(0.8) }
    check("resting trigger", []) { pad.rightTrigger.setValue(0.2) }
    check("right shoulder", .R) { pad.rightShoulder.setValue(1) }
    check("right trigger", .R) { pad.rightTrigger.setValue(1) }
    check("start", .start) { pad.buttonMenu.setValue(1) }
    check("select", .select) { pad.buttonOptions?.setValue(1) }
    check("d-pad up", .up) { pad.dpad.setValueForXAxis(0, yAxis: 1) }
    check("d-pad down right", [.down, .right]) { pad.dpad.setValueForXAxis(1, yAxis: -1) }
    check("stick up left", [.up, .left]) { pad.leftThumbstick.setValueForXAxis(-0.7, yAxis: 0.7) }
    check("stick drifting", []) { pad.leftThumbstick.setValueForXAxis(0.2, yAxis: -0.2) }
    check("run and jump", [.right, .A, .B]) { pad.dpad.setValueForXAxis(1, yAxis: 0); pad.buttonA.setValue(1); pad.buttonB.setValue(1) }
    print(bad == 0 ? "PASS" : "FAIL", "controller buttons"); exit(bad == 0 ? 0 : 1)
} }
