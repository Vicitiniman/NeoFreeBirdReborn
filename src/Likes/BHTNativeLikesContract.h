#pragma once
#include <stdint.h>

// Verified against the supplied X 12.55 build 55 arm64 T1Twitter image.
// Keep these inseparable: the new switch uses halfword table entries.
static const uintptr_t kBHTEntryFactoryOffset = 0x663944;
static const uintptr_t kBHTEntryFactoryJumpTableOffset = 0x1578E80;
static const uintptr_t kBHTBookmarksFactoryCaseOffset = 0x663AE0;
static const uint16_t kBHTBookmarksFactoryJump = 0x57;
static const uint8_t kBHTT1TwitterUUID[16] = {
    0xF5, 0x63, 0x9B, 0x22, 0xB3, 0x3D, 0x35, 0x41,
    0xB8, 0xB6, 0x3A, 0xAC, 0x9E, 0xB1, 0x9C, 0x6F
};
static const uint32_t kBHTEntryFactoryPrologue[] = {
    0xD10203FF, 0xA90557F6, 0xA9064FF4, 0xA9077BFD,
    0x9101C3FD, 0xAA0003E8, 0xF100681F, 0x54002308,
    0xAA0103F3, 0xD2800000, 0xB00078A9, 0x913A0129,
    0x1000008A, 0x7868792B, 0x8B0B094A, 0xD61F0140
};
static const uint32_t kBHTBookmarksFactoryCase[] = {
    0xD2800000, 0x94315024, 0x9435C1BC, 0xAA0003F4,
    0xAA1303E0, 0x9435C201, 0xAA0003F3, 0x9431528A,
    0x140000A7
};
