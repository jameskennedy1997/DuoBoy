#import "GBCore.h"
#include <CommonCrypto/CommonDigest.h>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <functional>
#include <mutex>
#include <pthread.h>
#include <thread>
#include <vector>
// mGBA is compiled with this but leaves it out of flags.h; without it, mCore's layout wouldn't match.
#define ENABLE_DIRECTORIES
#include <mgba/flags.h>
#include <mgba/core/config.h>
#include <mgba/core/core.h>
#include <mgba/core/log.h>
#include <mgba/core/serialize.h>
#include <mgba/gb/core.h>
#include <mgba/gba/core.h>
#include <mgba-util/audio-buffer.h>
#include <mgba-util/vfs.h>

using Clock = std::chrono::steady_clock;

static constexpr int kMaxPixels = 240 * 160, kStride = 256, kRows = 224;
static constexpr double kFrameSeconds = 70224.0 / 4194304.0;  // 59.7275 Hz, on every model
static constexpr int kRate = 48000, kAudioTarget = 2048;       // about 43 ms
static constexpr size_t kRing = 16384;

static NSError *GBError(NSString *text) {
    return [NSError errorWithDomain:@"DuoBoy" code:1 userInfo:@{NSLocalizedDescriptionKey: text}];
}
static NSData *digest(NSData *data) {
    NSMutableData *hash = [NSMutableData dataWithLength:CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, (unsigned char *)hash.mutableBytes);
    return hash;
}
static void quiet(mLogger *, int, mLogLevel, const char *, va_list) {}

@implementation GBCore {
    mCore *_core;
    NSURL *_saveURL, *_stateURL;
    NSData *_romDigest;
    NSData *_file;   // the save file's contents, if there is one
    uint64_t _stateFrame;  // when the state was last written
    NSData *_saved;  // what is on disk, or what the cartridge held at power-on
    std::vector<mColor> _video;
    std::thread _thread;
    std::mutex _stateLock, _frameLock, _audioLock;
    std::condition_variable _wake;
    std::atomic<uint32_t> _keys;
    std::atomic<uint64_t> _frames;
    std::atomic<bool> _saveFailed, _stateFailed, _saveDirty;
    bool _paused, _quit;  // guarded by _stateLock
    std::function<void()> _request;  // work for the emulation thread, guarded by _stateLock
    uint32_t _screen[kMaxPixels];
    int16_t _ring[kRing * 2];
    size_t _read, _write;  // running counts, guarded by _audioLock
    double _phase, _left, _right;
}

- (instancetype)initWithROM:(NSURL *)rom save:(NSURL *)save state:(NSURL *)state error:(NSError **)error {
    if (!(self = [super init])) return nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        static mLogger logger;
        logger.log = quiet;
        mLogSetDefaultLogger(&logger);
    });

    NSData *data = [NSData dataWithContentsOfURL:rom options:0 error:error];
    if (!data) return nil;
    VFile *romFile = data.length >= 0x150 && data.length <= 0x2000000 ? VFileMemChunk(data.bytes, data.length) : nullptr;
    // Go by what's in the file, not its name.
    for (auto create : {GBCoreCreate, GBACoreCreate}) {
        if (!romFile || _core) break;
        mCore *core = create();
        if (core->isROM(romFile)) _core = core;
        else free(core);
    }
    if (!_core) {
        if (romFile) romFile->close(romFile);
        if (error) *error = GBError(@"This file isn't a Game Boy game, or it's damaged.");
        return nil;
    }
    _core->init(_core);
    mCoreInitConfig(_core, nullptr);
    _isAdvance = _core->platform(_core) == mPLATFORM_GBA;
    _width = _isAdvance ? 240 : 160;
    _height = _isAdvance ? 160 : 144;

    NSData *saved = nil;
    if ([NSFileManager.defaultManager fileExistsAtPath:save.path]) {
        // Refuse to start on an unreadable save: running without it would overwrite it.
        saved = [NSData dataWithContentsOfURL:save options:0 error:error];
        if (!saved) { romFile->close(romFile); return nil; }
    }

    _saveURL = save;
    _stateURL = state;
    _romDigest = digest(data);
    _file = saved;
    _core->opts.skipBios = true;
    _core->opts.useBios = false;
    _core->opts.volume = 0x100;
    mCoreConfigSetDefaultIntValue(&_core->config, "sgb.borders", 0);
    _core->loadConfig(_core, &_core->config);
    _video.resize(kStride * kRows);
    _core->setVideoBuffer(_core, _video.data(), kStride);
    _core->setAudioBufferSize(_core, 8192);
    if (!_core->loadROM(_core, romFile)) {
        if (error) *error = GBError(@"This game couldn't be loaded.");
        return nil;
    }
    _core->loadSave(_core, VFileMemChunk(saved.bytes, saved.length));
    mCoreCallbacks callbacks{};
    callbacks.context = &_saveDirty;
    callbacks.savedataUpdated = [](void *flag) { *static_cast<std::atomic<bool> *>(flag) = true; };
    _core->addCoreCallbacks(_core, &callbacks);
    _core->reset(_core);
    _saved = saved ?: [self cartridgeSave];
    if (state && ![self readState]) _core->reset(_core);

    // The thread is joined in -stop, so it must not keep self alive.
    __unsafe_unretained GBCore *me = self;
    _thread = std::thread([me] { [me run]; });
    return self;
}

- (void)dealloc {
    [self stop];
    if (_core) {
        mCoreConfigDeinit(&_core->config);
        _core->deinit(_core);
    }
}

- (void)run {
    pthread_setname_np("Game Boy emulation");
    pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
    auto next = Clock::now();
    while (true) {
        {
            std::unique_lock<std::mutex> l(_stateLock);
            if (_request) {
                _request();
                _request = nullptr;
                _wake.notify_all();
                continue;
            }
            if (_paused && !_quit) {
                [self writeSave];
                [self writeState];
                _wake.wait(l, [&] { return !_paused || _quit || _request; });
                next = Clock::now();
                if (_request) continue;
            }
            if (_quit) break;
        }
        size_t queued;
        @autoreleasepool {
            _core->setKeys(_core, _keys);
            _core->runFrame(_core);
            {
                std::lock_guard<std::mutex> l(_frameLock);
                for (int y = 0; y < _height; y++)
                    memcpy(_screen + y * _width, _video.data() + y * kStride, _width * sizeof(uint32_t));
                _frames++;
            }
            queued = [self queueAudio];
            // mGBA raises this once a burst of save writes has gone quiet.
            if (_saveDirty.exchange(false)) [self writeSave];
        }
        // Follow the Game Boy's frame rate, nudged so the audio buffer neither drains nor grows.
        double drift = ((double)queued - kAudioTarget) / kRate;
        double step = kFrameSeconds + std::clamp(drift * 0.02, -0.0005, 0.0005);
        next += std::chrono::duration_cast<Clock::duration>(std::chrono::duration<double>(step));
        auto now = Clock::now();
        if (next > now) std::this_thread::sleep_until(next);
        else if (now - next > std::chrono::milliseconds(100)) next = now;
    }
    [self writeSave];
    [self writeState];
}

/// Converts mGBA's output to 48 kHz: 131 kHz on the Game Boy, 32 kHz or more on the Advance. Returns the number of frames waiting to be played.
- (size_t)queueAudio {
    mAudioBuffer *source = _core->getAudioBuffer(_core);
    const double step = (double)kRate / _core->audioSampleRate(_core);
    int16_t in[1024];
    std::lock_guard<std::mutex> l(_audioLock);
    while (size_t n = mAudioBufferRead(source, in, 512)) {
        for (size_t i = 0; i < n; i++) {
            // Each sample lasts `step` output frames, so share it out among the ones it touches.
            for (double left = step; left > 0;) {
                double part = std::min(left, 1 - _phase);
                _left += in[i * 2] * part;
                _right += in[i * 2 + 1] * part;
                _phase += part;
                left -= part;
                if (_phase < 1) continue;
                if (_write - _read < kRing) {
                    _ring[_write % kRing * 2] = (int16_t)_left;
                    _ring[_write % kRing * 2 + 1] = (int16_t)_right;
                    _write++;
                }
                _phase = _left = _right = 0;
            }
        }
    }
    // If nothing is playing the sound (during a call, say), drop the backlog instead of slowing the game.
    if (_write - _read > kAudioTarget * 4) _read = _write - kAudioTarget;
    return _write - _read;
}

- (NSData *)cartridgeSave {
    void *bytes = nullptr;
    size_t length = _core->savedataClone(_core, &bytes);
    NSData *data = length ? [NSData dataWithBytesNoCopy:bytes length:length freeWhenDone:YES] : [NSData data];
    if (!_isAdvance || !length || length >= _saved.length) return data;
    // mGBA works out an Advance cartridge's save chip as the game uses it, and may start with too small
    // a guess. Keep the rest of the file, or a pause at the wrong moment would cut the save short.
    NSMutableData *whole = [_saved mutableCopy];
    [whole replaceBytesInRange:NSMakeRange(0, length) withBytes:data.bytes];
    return whole;
}

/// Emulation thread only. Does nothing if the cartridge's save memory hasn't changed.
- (void)writeSave {
    NSData *data = [self cartridgeSave];
    if (!data.length || [data isEqualToData:_saved]) return;
    BOOL ok = [data writeToURL:_saveURL options:NSDataWritingAtomic error:nil];
    _saveFailed = !ok;
    if (ok) _saved = _file = data;
}

/// Ties a state to its game and to the save file beside it. If either has changed since (a save copied in from
/// another device, say), carrying on from the old state would undo or damage the newer one.
- (NSData *)stateHeader {
    NSMutableData *header = [_romDigest mutableCopy];
    [header appendData:digest(_file ?: [NSData data])];
    return header;
}

/// Emulation thread only.
- (void)writeState {
    if (!_stateURL || _frames == _stateFrame) return;
    BOOL ok = [[self stateWithFlags:0 header:[self stateHeader]] writeToURL:_stateURL options:NSDataWritingAtomic error:nil];
    _stateFailed = !ok;
    if (ok) _stateFrame = _frames;
}

- (nullable NSData *)stateWithFlags:(int)flags header:(NSData *)header {
    VFile *file = VFileMemChunk(nullptr, 0);
    NSMutableData *data = nil;
    if (mCoreSaveStateNamed(_core, file, flags)) {
        data = [header mutableCopy];
        size_t size = file->size(file);
        data.length += size;
        file->seek(file, 0, SEEK_SET);
        if (file->read(file, (char *)data.mutableBytes + header.length, size) != (ssize_t)size) data = nil;
    }
    file->close(file);
    return data;
}

- (BOOL)loadState:(nullable NSData *)data flags:(int)flags header:(NSData *)header {
    if (data.length <= header.length || ![[data subdataWithRange:NSMakeRange(0, header.length)] isEqualToData:header]) return NO;
    VFile *file = VFileMemChunk((const char *)data.bytes + header.length, data.length - header.length);
    BOOL ok = mCoreLoadStateNamed(_core, file, flags);
    file->close(file);
    return ok;
}

/// Runs `work` on the emulation thread, between frames, and waits for it.
- (BOOL)perform:(std::function<BOOL()>)work {
    std::unique_lock<std::mutex> l(_stateLock);
    if (_quit) return NO;
    BOOL ok = NO;
    _request = [&] { @autoreleasepool { ok = work(); } };
    _wake.notify_all();
    _wake.wait(l, [&] { return !_request; });
    return ok;
}

- (BOOL)saveSlot:(NSURL *)slot {
    return [self perform:[&]() -> BOOL {
        return [[self stateWithFlags:SAVESTATE_SAVEDATA header:_romDigest] writeToURL:slot options:NSDataWritingAtomic error:nil];
    }];
}

- (BOOL)loadSlot:(NSURL *)slot {
    NSData *data = [NSData dataWithContentsOfURL:slot];
    return [self perform:[&]() -> BOOL {
        NSData *now = [self stateWithFlags:SAVESTATE_SAVEDATA header:_romDigest];
        if (!now) return NO;
        BOOL ok = [self loadState:data flags:SAVESTATE_SAVEDATA header:_romDigest];
        if (!ok) [self loadState:now flags:SAVESTATE_SAVEDATA header:_romDigest];
        // The save file and the place to carry on from both have to follow.
        [self writeSave];
        _stateFrame = UINT64_MAX;
        [self writeState];
        return ok;
    }];
}

/// Returns NO if there's nothing to carry on from. The core may then need a reset.
- (BOOL)readState {
    return [self loadState:[NSData dataWithContentsOfURL:_stateURL] flags:0 header:[self stateHeader]];
}

- (void)stop {
    { std::lock_guard<std::mutex> l(_stateLock); _quit = true; }
    _wake.notify_all();
    if (_thread.joinable()) _thread.join();
}

- (GBKeys)pressedKeys { return (GBKeys)_keys.load(); }
- (void)setPressedKeys:(GBKeys)keys { _keys = keys; }
- (BOOL)paused { std::lock_guard<std::mutex> l(_stateLock); return _paused; }
- (void)setPaused:(BOOL)paused {
    { std::lock_guard<std::mutex> l(_stateLock); _paused = paused; }
    _wake.notify_all();
}
- (BOOL)saveFailed { return _saveFailed || _stateFailed; }
- (uint64_t)frameCount { return _frames; }

- (BOOL)copyScreen:(uint32_t *)pixels lastFrame:(uint64_t *)lastFrame {
    std::lock_guard<std::mutex> l(_frameLock);
    if (_frames == *lastFrame) return NO;
    *lastFrame = _frames;
    memcpy(pixels, _screen, _width * _height * sizeof(uint32_t));
    return YES;
}

- (int)readAudio:(int16_t *)samples frames:(int)frames {
    std::lock_guard<std::mutex> l(_audioLock);
    int n = (int)std::min<size_t>(frames, _write - _read);
    for (int i = 0; i < n; i++, _read++) memcpy(samples + i * 2, _ring + _read % kRing * 2, 4);
    return n;
}
@end
