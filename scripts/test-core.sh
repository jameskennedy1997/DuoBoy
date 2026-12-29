#!/bin/bash
# Runs the emulator bridge natively on this Mac against the test cartridges.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
[ -f build/lib/macosx/libmgba.a ] || ./scripts/build-core.sh macosx >/dev/null
python3 TestROM/build.py demo App/Resources/Demo.gbc
python3 TestROM/build.py save build/save-test.gbc
python3 TestROM/advance.py demo App/Resources/DemoAdvance.gba
python3 TestROM/advance.py sram build/sram-test.gba
python3 TestROM/advance.py flash build/flash-test.gba
xcrun clang++ -std=c++17 -fobjc-arc -O2 -Wall ${SAN:-} -IApp/Bridge -Ibuild/core-macosx/include -IVendor/mgba/include \
  Tests/core_test.mm App/Bridge/GBCore.mm build/lib/macosx/libmgba.a -framework Foundation -o build/core_test
xcrun swiftc -import-objc-header App/Bridge/GBCore.h App/Gamepad.swift Tests/gamepad_test.swift -o build/gamepad_test
roms=(App/Resources/Demo.gbc build/save-test.gbc App/Resources/DemoAdvance.gba build/sram-test.gba build/flash-test.gba)
# The main checks, then carrying on where you left off: Game Boy, and the Advance with each kind of save. All at once.
pids=()
for part in "" game sram flash; do build/core_test "${roms[@]}" $part > "build/test-${part:-main}.log" 2>&1 & pids+=($!); done
build/gamepad_test & pids+=($!)
failed=0; for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
cat build/test-{main,game,sram,flash}.log
exit $failed
