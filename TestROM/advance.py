"""Assembles advance.s with Apple's clang: advance.py demo|sram|flash output.gba"""
import pathlib, struct, subprocess, sys, tempfile
here = pathlib.Path(__file__).parent
with tempfile.TemporaryDirectory() as d:
    o = pathlib.Path(d, "a.o")
    save = {"demo": 0, "sram": 1, "flash": 2}[sys.argv[1]]
    subprocess.run(["xcrun", "clang", "-target", "armv4t-none-eabi", "-c", f"-Wa,-defsym,SAVE={save}",
                    here / "advance.s", "-o", o], check=True)
    elf = o.read_bytes()
# The code doesn't depend on where it's loaded, so its section is the whole cartridge.
at, size, count, names = struct.unpack_from("<I", elf, 32)[0], *struct.unpack_from("<HHH", elf, 46)
sections = [struct.unpack_from("<10I", elf, at + i * size) for i in range(count)]
name = lambda s: elf[sections[names][4] + s[0]:].split(b"\0")[0]
assert not any(name(s) == b".rel.text" for s in sections), "code needs linking"
text = next(s for s in sections if name(s) == b".text")
code = elf[text[4]:text[4] + text[5]]
pathlib.Path(sys.argv[2]).write_bytes(code.ljust(0x8000, b"\0"))
