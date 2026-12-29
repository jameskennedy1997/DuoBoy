"""Assembles the demo cartridge (original code): eight lights, one per button, and a beep.
With "save" it becomes a battery cartridge that adds one to its first save byte at each boot."""
import pathlib, sys
code, labels, fixes = bytearray(), {}, []
def b(*xs): code.extend(xs)
def label(n): labels[n] = len(code)
def jr(op, n): b(op, 0); fixes.append((len(code) - 1, n))
def out(port, v): b(0x3E, v, 0xE0, port)          # ld a,v / ldh (port),a
def ld16(op, v): b(op, v & 255, v >> 8)
JR, JRNZ, JRZ, HL, DE, BC = 0x18, 0x20, 0x28, 0x21, 0x11, 0x01

b(0xF3); ld16(0x31, 0xFFFE)                        # di / ld sp
label("off"); b(0xF0, 0x44, 0xFE, 144); jr(JRNZ, "off"); out(0x40, 0)
out(0x68, 0x80)                                    # colours: background, idle, pressed, spare
for c in (0x1CA5, 0x318C, 0x03FF, 0x0320): out(0x69, c & 255); out(0x69, c >> 8)
out(0x47, 0xE4)
ld16(HL, 0x8000)                                   # four solid tiles
for t in range(4):
    b(0x06, 8); label(f"t{t}")
    b(0x3E, 255 * (t & 1), 0x22, 0x3E, 255 * (t >> 1), 0x22, 0x05); jr(JRNZ, f"t{t}")
ld16(HL, 0x9800); ld16(BC, 0x0400)
label("map"); b(0xAF, 0x22, 0x0B, 0x78, 0xB1); jr(JRNZ, "map")
out(0x26, 0x80); out(0x24, 0x77); out(0x25, 0xFF)
b(0x3E, 0x0A, 0xEA, 0, 0, 0x21, 0x00, 0xA0, 0x34, 0xAF, 0xEA, 0, 0)   # save RAM: inc (A000)
out(0x40, 0x91); b(0x0E, 0)                        # c = buttons last frame
label("loop")
label("w1"); b(0xF0, 0x44, 0xFE, 144); jr(JRZ, "w1")
label("w2"); b(0xF0, 0x44, 0xFE, 144); jr(JRNZ, "w2")
out(0x00, 0x20); b(0xF0, 0, 0xF0, 0, 0x2F, 0xE6, 15, 0xCB, 0x37, 0x47)   # directions to b's high half
out(0x00, 0x10); b(*[0xF0, 0] * 4, 0x2F, 0xE6, 15, 0xB0, 0x47)            # buttons to its low half
for k in range(8):
    ld16(HL, 0x9800 + 32 * (3 + 7 * (k // 4)) + 1 + 5 * (k % 4))
    b(0x3E, 1, 0xCB, 0x40 + 8 * k); jr(JRZ, f"d{k}"); b(0x3C); label(f"d{k}")   # tile 1, or 2 if pressed
    for row in range(3):
        b(0x22, 0x22, 0x77)
        if row < 2: ld16(DE, 30); b(0x19)
b(0x78, 0xB7); jr(JRNZ, "down"); out(0x17, 0); jr(JR, "done")
label("down"); b(0x79, 0xB7); jr(JRNZ, "done")
out(0x16, 0x80); out(0x17, 0xF0); out(0x18, 0xD6); out(0x19, 0x86)
label("done"); b(0x48, 0xC3); at = 0x150 + labels["loop"]; b(at & 255, at >> 8)

for pos, n in fixes:
    d = labels[n] - pos - 1
    assert -128 <= d < 128, n
    code[pos] = d & 255
rom = bytearray(0x8000)
rom[0x100:0x104] = b"\x00\xC3\x50\x01"
rom[0x104:0x108] = b"\xCE\xED\x66\x66"             # just enough header for emulators to recognise
rom[0x134:0x13D] = b"DUO DEMO\0"; rom[0x143] = 0x80
if sys.argv[1] == "save": rom[0x147], rom[0x149] = 3, 2
rom[0x14D] = -sum(rom[0x134:0x14D]) - 25 & 255
rom[0x150:0x150 + len(code)] = code
pathlib.Path(sys.argv[2]).write_bytes(rom)
