//
//  ImmersivePlayer.x
//  NeoFreeBird
//

#import "HookHelpers.h"
#include <string.h>

// MARK: - Immersive Player Timestamp

// Resolve declaration indexes by their reflected names. X 12.40 removed a
// field and added three more; an offset vector cannot fix a wrong ordinal.
static BOOL cardStateFieldIndex(const uint8_t* descriptor,
                                const char* fieldName,
                                uint32_t* result) {
    int32_t relative = *(const int32_t*)(descriptor + 16);
    if (!relative) return NO;
    const uint8_t* fields = descriptor + 16 + relative;
    uint16_t recordSize = *(const uint16_t*)(fields + 10);
    uint32_t count = *(const uint32_t*)(fields + 12);
    if (recordSize < 12 || recordSize > 64 || count == 0 || count > 128 ||
        count != *(const uint32_t*)(descriptor + 20)) return NO;
    for (uint32_t index = 0; index < count; index++) {
        const uint8_t* nameField = fields + 16 + index * recordSize + 8;
        int32_t nameOffset = *(const int32_t*)nameField;
        if (nameOffset && strncmp((const char*)nameField + nameOffset, fieldName, 64) == 0) {
            *result = index;
            return YES;
        }
    }
    return NO;
}

static const uint8_t* immersiveCardStateMetadata(void) {
    static const uint8_t* metadata;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        const void* (*getType)(const char*, size_t, const void*,
                               const void* const*) =
            dlsym(RTLD_DEFAULT, "swift_getTypeByMangledNameInEnvironment");
        if (getType) {
            const char* mangledName = "14T1TwitterSwift18ImmersiveCardStateV";
            metadata = getType(mangledName, strlen(mangledName), NULL, NULL);
        }
    });
    return metadata;
}

// Resolve both stored Bool offsets once. A missing record, changed type or
// invalid instance layout leaves the player's original alpha in charge.
typedef struct {
    int32_t panning;
    int32_t chromeFaded;
} BHTCardFlagOffsets;

static BOOL cardStateBoolOffset(const uint8_t* metadata, const char* name, int32_t* offset) {
    if (!metadata) return NO;
    const uint8_t* descriptor = *(const uint8_t* const*)(metadata + 8);
    uint32_t index = 0;
    if (!descriptor || !cardStateFieldIndex(descriptor, name, &index)) return NO;
    uint32_t vector = *(const uint32_t*)(descriptor + 24);
    if (vector < 2 || vector > 128) return NO;
    const uint8_t* fields = descriptor + 16 + *(const int32_t*)(descriptor + 16);
    uint16_t recordSize = *(const uint16_t*)(fields + 10);
    const uint8_t* typeField = fields + 16 + index * recordSize + 4;
    int32_t relative = *(const int32_t*)typeField;
    if (!relative || memcmp(typeField + relative, "Sb", 3) != 0) return NO;
    const int32_t* offsets = (const int32_t*)(metadata + vector * sizeof(void*));
    if (offsets[index] < 9) return NO;
    *offset = offsets[index];
    return YES;
}

static BOOL resolveCardFlags(const uint8_t* metadata, BHTCardFlagOffsets* flags) {
    return cardStateBoolOffset(metadata, "isPanningBetweenCards", &flags->panning) &&
           cardStateBoolOffset(metadata, "isChromeFadedOutWhilePanning", &flags->chromeFaded) &&
           flags->panning != flags->chromeFaded;
}

// displayMode is a Swift enum stored as an 8-byte case index followed by a
// discriminator tag (0 = the repliesPanning payload case, 1 = an empty case).
// Empty cases: regular = 0, repliesOpen = 1, repliesCompletelyOpen = 2,
// controlsHidden = 3, scrubbing = 4, statusExpanded = 5.
static BOOL progressLabelAlphaFromState(id pluginView, CGFloat* outAlpha) {
    if (!BHTIsSupportedHost()) return NO;
    Ivar stateIvar = class_getInstanceVariable([pluginView class], "state");
    if (!stateIvar) {
        return NO;
    }

    static dispatch_once_t once;
    static BOOL available;
    static BHTCardFlagOffsets flags;
    dispatch_once(&once, ^{
        available = resolveCardFlags(immersiveCardStateMetadata(), &flags);
    });
    if (!available) return NO;
    ptrdiff_t offset = ivar_getOffset(stateIvar);
    size_t size = class_getInstanceSize([pluginView class]);
    if (offset < (ptrdiff_t)sizeof(void*) || (size_t)offset >= size ||
        (size_t)MAX(flags.panning, flags.chromeFaded) >= size - (size_t)offset) return NO;

    const uint8_t* state = (const uint8_t*)(__bridge void*)pluginView + offset;
    uint64_t displayModeCase;
    memcpy(&displayModeCase, state, sizeof(displayModeCase));
    uint8_t displayModeTag = state[8];
    if (displayModeTag > 1 || (displayModeTag == 1 && displayModeCase > 5) ||
        state[flags.panning] > 1 || state[flags.chromeFaded] > 1) return NO;
    BOOL visible = displayModeTag == 1 && (displayModeCase == 0 || displayModeCase > 3) &&
                   !state[flags.panning] && !state[flags.chromeFaded];

    *outAlpha = visible ? 1.0 : 0.0;
    return YES;
}

%hook _TtC14T1TwitterSwift32ImmersiveProgressLabelPluginView

- (void)setAlpha:(CGFloat)alpha {
    if ([BHTSettings boolForKey:@"restore_video_timestamp"]) {
        CGFloat stateAlpha;
        if (progressLabelAlphaFromState(self, &stateAlpha)) {
            alpha = stateAlpha;
        }
    }

    %orig(alpha);
}

%end

// MARK: - Disable Immersive Feed Scrolling

// The card pan drives vertical paging between videos; blocking it lets the
// swipe-down dismiss gesture take over.
static BOOL isImmersiveCardPan(id viewController,
                               UIGestureRecognizer* gesture) {
    Ivar panIvar =
        class_getInstanceVariable([viewController class], "panRecognizer");
    if (!panIvar) {
        panIvar = class_getInstanceVariable([viewController class],
                                           "$__lazy_storage_$_panRecognizer");
    }
    return panIvar && object_getIvar(viewController, panIvar) == gesture;
}

%hook T1ImmersiveViewController

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer*)gesture {
    if ([BHTSettings boolForKey:@"disable_immersive_scroll"] &&
        isImmersiveCardPan(self, gesture)) {
        return NO;
    }

    return %orig;
}

%end

// T1ImmersiveViewControllerV2 was removed in X 12.24.1.
