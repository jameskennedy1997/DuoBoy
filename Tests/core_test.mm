#import "GBCore.h"
#include <vector>
static int failures = 0;
static void check(bool ok, const char *what) { printf("%s %s\n", ok ? "PASS" : "FAIL", what); failures += !ok; }
static std::vector<uint32_t> s(240*160);
static void settle(GBCore *c, int frames = 5) {
    uint64_t want = c.frameCount + frames, last = 0;
    for (int i = 0; i < 3000 && c.frameCount < want; i++) usleep(1000);
    [c copyScreen:s.data() lastFrame:&last];
}
static uint32_t light(int k) { return s[(24 + 56*(k/4) + 12)*160 + 8 + 40*(k%4) + 12] & 0xFFFFFF; }
// The middle of each light on the Advance cartridge, in key order.
static uint32_t light2(int k) {
    static const int at[10][2] = {{53,17},{43,23},{25,35},{35,35},{18,20},{6,20},{12,14},{12,26},{49,4},{10,4}};
    return s[at[k][1]*4*240 + at[k][0]*4] & 0xFFFFFF;
}
static double pitch(GBCore *c) {
    static int16_t a[32000]; while ([c readAudio:a frames:4800] == 4800) {}
    settle(c, 15); int n = [c readAudio:a frames:16000], lo = 0, hi = 0, cross = 0;
    for (int i = 0; i < n; i++) { lo = MIN(lo, a[i*2]); hi = MAX(hi, a[i*2]); }
    int mid = (lo + hi) / 2; for (int i = 1; i < n; i++) cross += (a[i*2-2] <= mid) != (a[i*2] <= mid);
    return hi - lo > 500 ? cross * 24000.0 / n : 0;
}
static uint8_t byteAt(NSURL *u, size_t i) { NSData *d = [NSData dataWithContentsOfURL:u]; return d.length > i ? ((uint8_t *)d.bytes)[i] : 0; }
static void advance(NSURL *demo, NSURL *sram, NSURL *flash, NSURL *sav) {
    NSError *e = nil; NSFileManager *fm = NSFileManager.defaultManager;
    GBCore *c = [[GBCore alloc] initWithROM:demo save:sav state:nil error:&e];
    check(c && c.isAdvance && c.width == 240 && c.height == 160, "Advance: demo loads at 240x160"); if (!c) return;
    settle(c, 20); uint32_t off = light2(0); bool each = off != (s[0] & 0xFFFFFF);
    for (int k = 0; k < 10; k++) { c.pressedKeys = (GBKeys)(1u << k); settle(c);
        for (int j = 0; j < 10; j++) each &= (light2(j) != off) == (j == k); }
    check(each, "Advance: all 10 buttons light exactly their own box");
    c.pressedKeys = (GBKeys)(GBKeysR | GBKeysA | GBKeysLeft); settle(c);
    bool held = true; for (int j = 0; j < 10; j++) held &= (light2(j) != off) == (j == 8 || j == 0 || j == 5);
    check(held, "Advance: R can be held with other buttons"); uint32_t on = light2(8);
    check((on & 0xFF) > 200 && (on >> 16 & 0xFF) < 60, "Advance: colours are right (yellow)");
    double hz = pitch(c); printf("     %.0f Hz\n", hz); check(hz > 425 && hz < 455, "Advance: sound plays at the right pitch");
    static int16_t a[96000]; while ([c readAudio:a frames:4800] == 4800) {} settle(c, 3);
    uint64_t f = c.frameCount; double t0 = NSProcessInfo.processInfo.systemUptime, dt; long played = 0; int gaps = 0;
    while ((dt = NSProcessInfo.processInfo.systemUptime - t0) < 4) { long due = dt * 48000 - played; int got = [c readAudio:a frames:(int)MIN(due, 48000)]; if (dt > 0.5 && got < due) gaps++; played += due; usleep(8000); }
    double fps = (c.frameCount - f) / dt; printf("     %.1f fps, %d audio gaps\n", fps, gaps);
    check(gaps == 0, "Advance: sound plays without gaps"); check(fps > 59.3 && fps < 60.2, "Advance: runs at full speed");
    [c stop]; check(![fm fileExistsAtPath:sav.path], "Advance: a game without saves leaves no save file");

    auto boot = [&](NSURL *rom) { GBCore *g = [[GBCore alloc] initWithROM:rom save:sav state:nil error:&e]; settle(g, 6); [g stop]; };
    boot(sram); size_t size = [NSData dataWithContentsOfURL:sav].length; uint8_t first = byteAt(sav, 0); boot(sram);
    check(size == 32768 && byteAt(sav, 0) == uint8_t(first + 1), "Advance: battery saves persist, at the standard size");
    [fm removeItemAtURL:sav error:nil];
    boot(flash); size = [NSData dataWithContentsOfURL:sav].length; first = byteAt(sav, 65536); boot(flash);
    check(size == 131072 && byteAt(sav, 65536) == uint8_t(first + 1), "Advance: flash saves persist, both banks");
    // A bigger file than the save chip needs, such as one with clock data from another emulator.
    NSMutableData *big = [NSMutableData dataWithLength:32768 + 16]; memset((char *)big.mutableBytes + 32768, 7, 16); [big writeToURL:sav atomically:YES];
    boot(sram); NSData *after = [NSData dataWithContentsOfURL:sav];
    check(after.length == big.length && byteAt(sav, 0) == 1 && byteAt(sav, 32775) == 7, "Advance: nothing is cut off a longer save");
    [fm removeItemAtURL:sav error:nil];
}
/// `counter` adds one to its save each time it boots, so a resumed game leaves the count alone.
static void resume(NSURL *demo, NSURL *counter, NSURL *other, bool isAdvance, size_t at) { @autoreleasepool {
    printf("     Carrying on, %s:\n", isAdvance ? "Advance" : "Game Boy");
    NSError *e = nil; NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *(^temp)(void) = ^{ return [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]]; };
    NSURL *sav = temp(), *st = temp();
    auto boot = [&](NSURL *rom) { GBCore *g = [[GBCore alloc] initWithROM:rom save:sav state:st error:&e]; settle(g, 6); [g stop]; return byteAt(sav, at); };
    uint8_t first = boot(counter);
    check([fm fileExistsAtPath:st.path], "leaving a game keeps its place");
    check(boot(counter) == first && boot(counter) == first, "coming back carries on instead of starting again");
    [fm removeItemAtURL:st error:nil]; uint8_t second = boot(counter);
    check(second == uint8_t(first + 1), "restarting starts again and keeps the save");
    NSMutableData *d = [NSMutableData dataWithContentsOfURL:sav]; ((uint8_t *)d.mutableBytes)[at] = 100; [d writeToURL:sav atomically:YES];
    check(boot(counter) == 101, "a save changed elsewhere wins over the old place");
    NSData *good = [NSData dataWithContentsOfURL:st];
    [[good subdataWithRange:NSMakeRange(0, good.length / 2)] writeToURL:st atomically:YES];
    check(boot(counter) == 102, "a damaged place is ignored");
    GBCore *g = [[GBCore alloc] initWithROM:counter save:sav state:st error:&e]; settle(g, 6); g.paused = YES; usleep(150000);
    NSDate *when = [fm attributesOfItemAtPath:st.path error:nil].fileModificationDate;
    check(when && -when.timeIntervalSinceNow < 1, "pausing keeps the place too, in case the app is closed"); [g stop];
    [fm removeItemAtURL:sav error:nil];
    g = [[GBCore alloc] initWithROM:other save:sav state:st error:&e]; settle(g, 6); [g stop];  // the place now belongs to a different game
    g = [[GBCore alloc] initWithROM:demo save:sav state:st error:&e]; settle(g, 20);
    auto lamp = [&](int k) { return isAdvance ? light2(k) : light(k); };
    uint32_t off = lamp(0); [g stop];
    g = [[GBCore alloc] initWithROM:demo save:sav state:st error:&e]; settle(g, 10);
    g.pressedKeys = GBKeysA; settle(g); double hz = pitch(g); bool ok = lamp(0) != off && lamp(1) == off; g.pressedKeys = (GBKeys)0; settle(g); ok &= lamp(0) == off; [g stop];
    printf("     %.0f Hz\n", hz); check(ok, "picture and buttons work after coming back"); check(hz > 425 && hz < 455, "sound carries on after coming back");
    [fm removeItemAtURL:sav error:nil]; [fm removeItemAtURL:st error:nil];

    // Save slots. Keep a moment, start the game again so its save moves on, then go back.
    NSURL *slot = temp(), *bad = temp();
    uint8_t kept = boot(counter);
    g = [[GBCore alloc] initWithROM:counter save:sav state:st error:&e]; settle(g, 6); g.paused = YES;
    check([g saveSlot:slot] && [fm fileExistsAtPath:slot.path], "a slot can be saved while paused"); [g stop];
    check(![g saveSlot:bad], "a stopped game doesn't hang on a slot");
    [fm removeItemAtURL:st error:nil]; uint8_t later = boot(counter);
    g = [[GBCore alloc] initWithROM:counter save:sav state:st error:&e]; settle(g, 6);
    [[[NSData dataWithContentsOfURL:slot] subdataWithRange:NSMakeRange(0, 5000)] writeToURL:bad atomically:YES];
    check(![g loadSlot:bad] && ![g loadSlot:temp()], "a damaged or missing slot is refused");
    settle(g, 10); g.paused = YES; usleep(150000); check(byteAt(sav, at) == later, "refusing a slot leaves the save alone");
    check([g loadSlot:slot] && byteAt(sav, at) == kept && later != kept, "a slot brings its save back with it");
    uint64_t f = g.frameCount; g.paused = NO; settle(g, 10); check(g.frameCount > f, "the game runs on after loading a slot"); [g stop];
    check(byteAt(sav, at) == kept && boot(counter) == kept, "leaving after loading a slot keeps that place");
    [fm removeItemAtURL:st error:nil]; check(boot(counter) == uint8_t(kept + 1), "the save from a slot still works after a restart");
    g = [[GBCore alloc] initWithROM:demo save:temp() state:nil error:&e]; settle(g, 10);
    check(![g loadSlot:slot], "another game's slot is refused");
    g.pressedKeys = GBKeysA; settle(g, 10); check([g saveSlot:bad], "a slot can be saved while playing");
    g.pressedKeys = (GBKeys)0; settle(g, 10); check([g loadSlot:bad], "a slot can be loaded while playing");
    settle(g, 10); check(lamp(0) == off, "buttons are read afresh after loading a slot"); [g stop];
    for (NSURL *u in @[sav, st, slot, bad]) [fm removeItemAtURL:u error:nil];
} }
int main(int argc, char **argv) { @autoreleasepool {
    auto url = [](const char *p) { return [NSURL fileURLWithPath:@(p)]; };
    NSURL *sav = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
    if (argc > 6) { if (argv[6][0] == 'g') resume(url(argv[1]), url(argv[2]), url(argv[3]), false, 0);
        else if (argv[6][0] == 's') resume(url(argv[3]), url(argv[4]), url(argv[1]), true, 0);
        else resume(url(argv[3]), url(argv[5]), url(argv[1]), true, 65536);
        return failures != 0; }
    NSFileManager *fm = NSFileManager.defaultManager; NSError *e = nil;
    GBCore *c = [[GBCore alloc] initWithROM:url(argv[1]) save:sav state:nil error:&e];
    check(c != nil, "demo loads"); if (!c) return 1;
    settle(c, 20); uint32_t off = light(0); bool each = true;
    printf("     idle colour %06x, background %06x\n", off, s[0] & 0xFFFFFF);
    for (int k = 0; k < 8; k++) { c.pressedKeys = (GBKeys)(1u << k); settle(c);
        for (int j = 0; j < 8; j++) each &= (light(j) != off) == (j == k); }
    uint32_t on = light(7);
    check(each, "all 8 buttons light exactly their own box"); check((on & 0xFF) > 200 && (on >> 16 & 0xFF) < 60, "colours are right (yellow)");
    std::vector<int16_t> a(40000); while ([c readAudio:a.data() frames:4800] == 4800) {}
    settle(c, 30); int n = [c readAudio:a.data() frames:16000], cross = 0, lo = 0, hi = 0;
    for (int i = 1; i < n; i++) { int x = a[i*2]; lo = MIN(lo, x); hi = MAX(hi, x); }
    int mid = (lo + hi) / 2; for (int i = 1; i < n; i++) cross += (a[i*2-2] <= mid) != (a[i*2] <= mid);
    double hz = n ? cross * 24000.0 / n : 0; printf("     %d audio frames, range %d..%d, %.0f Hz\n", n, lo, hi, hz);
    check(hi - lo > 1000 && hz > 425 && hz < 455, "sound plays at the right pitch (440 Hz)");
    c.pressedKeys = (GBKeys)0;
    c.paused = YES; usleep(100000); uint64_t f = c.frameCount; usleep(200000); check(c.frameCount == f, "pause stops emulation");
    c.paused = NO; while ([c readAudio:a.data() frames:4800] == 4800) {} settle(c, 3); f = c.frameCount; double t0 = NSProcessInfo.processInfo.systemUptime, dt; long played = 0; int gaps = 0;
    while ((dt = NSProcessInfo.processInfo.systemUptime - t0) < 4) { long due = dt * 48000 - played; int got = [c readAudio:a.data() frames:(int)due]; if (dt > 0.5 && got < due) gaps++; played += due; usleep(8000); }
    double fps = (c.frameCount - f) / dt; printf("     %d audio gaps\n", gaps); check(gaps == 0, "sound plays without gaps"); printf("     %.1f fps\n", fps);
    check(fps > 59.3 && fps < 60.2, "runs at Game Boy speed"); [c stop];
    check(![fm fileExistsAtPath:sav.path], "a game without saves leaves no save file");
    uint8_t seen[3] = {};
    for (int i = 0; i < 3; i++) { GBCore *g = [[GBCore alloc] initWithROM:url(argv[2]) save:sav state:nil error:&e]; settle(g, 4);
        if (i == 0) { g.paused = YES; usleep(100000); check([fm fileExistsAtPath:sav.path], "pausing right after a save writes it"); }
        [g stop]; NSData *d = [NSData dataWithContentsOfURL:sav]; if (d.length) seen[i] = ((uint8_t *)d.bytes)[0];
        if (!i) check(d.length == 8192, "save is the standard size other emulators use"); }
    printf("     save byte per boot: %d %d %d\n", seen[0], seen[1], seen[2]);
    check(seen[1] == uint8_t(seen[0]+1) && seen[2] == uint8_t(seen[1]+1), "saves persist between runs");
    e = nil; check(![[GBCore alloc] initWithROM:url(argv[0]) save:sav state:nil error:&e] && e, "a non-game file is rejected");
    [fm removeItemAtURL:sav error:nil];
    advance(url(argv[3]), url(argv[4]), url(argv[5]), sav);
    return failures != 0;
} }
