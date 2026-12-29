#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Game Boy and Game Boy Advance buttons, numbered as mGBA's key bits.
typedef NS_OPTIONS(uint32_t, GBKeys) {
    GBKeysA = 1 << 0, GBKeysB = 1 << 1, GBKeysSelect = 1 << 2, GBKeysStart = 1 << 3,
    GBKeysRight = 1 << 4, GBKeysLeft = 1 << 5, GBKeysUp = 1 << 6, GBKeysDown = 1 << 7,
    GBKeysR = 1 << 8, GBKeysL = 1 << 9,
};

/// One running Game Boy, Game Boy Color or Game Boy Advance. Emulation happens on its own thread;
/// every member is safe to use from any thread.
@interface GBCore : NSObject

/// Carries on from `state` if it was left there by this same game and save; otherwise starts from the beginning.
/// It's rewritten on every pause and stop.
- (nullable instancetype)initWithROM:(NSURL *)rom save:(NSURL *)save state:(nullable NSURL *)state error:(NSError **)error;
- (instancetype)init NS_UNAVAILABLE;

/// A Game Boy Advance: a wider picture, and L and R.
@property (nonatomic, readonly) BOOL isAdvance;
/// 160x144, or 240x160 on the Advance.
@property (nonatomic, readonly) int width, height;

@property (atomic) GBKeys pressedKeys;
/// Pausing also writes any unsaved cartridge data, and the place to carry on from.
@property (atomic) BOOL paused;
@property (atomic, readonly) uint64_t frameCount;
/// Set when a save, or the place to carry on from, could not be written to disk.
@property (atomic, readonly) BOOL saveFailed;

/// Copies the newest RGBX image, `width` by `height`. Returns NO if nothing changed since `lastFrame`.
- (BOOL)copyScreen:(uint32_t *)pixels lastFrame:(uint64_t *)lastFrame;
/// Fills interleaved 48 kHz stereo; returns the number of frames written.
- (int)readAudio:(int16_t *)samples frames:(int)frames;

/// Keeps this exact moment, cartridge save included, in a file of its own.
- (BOOL)saveSlot:(NSURL *)slot;
/// Goes back to a kept moment, cartridge save included. If it can't, returns NO and leaves the game as it was.
- (BOOL)loadSlot:(NSURL *)slot;

/// Stops emulation, writes the save and the place to carry on from, and waits for the thread to finish.
- (void)stop;
@end

NS_ASSUME_NONNULL_END
