#pragma once

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstring>
#include <vector>

// Parts.swift sends two columns of twelve macroblock-aligned tiles in a
// continuous H.264 stream. A picture only replaces the tiles in its mask.
struct ScreenParts {
    int width = 0, height = 0;
    std::vector<uint8_t> pixels;
    std::array<std::vector<uint8_t>, 8> pages;

    bool update(uint32_t mask, const uint8_t *src, int length, int w, int h, int stride, int slice) {
        if (!src || w <= 0 || h <= 0 || w > 8192 || h > 8192 || (w | h) & 1 ||
            w * h > 4096 * 2160 || stride < w || slice < h ||
            int64_t(stride) * (int64_t(slice) + h / 2) > length) return false;
        if (width != w || height != h) {
            width = w;
            height = h;
            pixels.assign(w * h * 3 / 2, 128);
            pages = {};
        }
        eachTile(mask, [&](int x, int count, int top, int end) {
            for (int y = top; y < end; ++y)
                memcpy(pixels.data() + y * w + x, src + y * stride + x, count);
            for (int y = top / 2; y < end / 2; ++y)
                memcpy(pixels.data() + (h + y) * w + x, src + (slice + y) * stride + x, count);
        });
        return true;
    }

    template<class Visit> void eachTile(uint32_t mask, Visit visit) const {
        int mid = width * 8 / 15 & ~15;
        for (int i = 0; i < 24; ++i) {
            if (!(mask & (1u << i))) continue;
            int x = i % 2 ? mid : 0;
            int count = i % 2 ? width - mid : mid;
            int top = i / 2 * height / 12 & ~15;
            int end = i >= 22 ? height : ((i / 2 + 1) * height / 12 & ~15);
            visit(x, count, top, end);
        }
    }

    bool preview(const uint8_t *body, size_t length, uint32_t held);

    // Words go underneath the tiles already received. Save/restore includes
    // the preview, but subsequent H.264 pictures always take precedence.
    void applyPreview(const uint8_t *rgba, uint32_t held) {
        eachTile(~held, [&](int x, int count, int top, int end) {
            for (int y = top; y < end; ++y) {
                for (int col = x; col < x + count; ++col) {
                    int i = y * width + col;
                    int r = rgba[i*4], g = rgba[i*4+1], b = rgba[i*4+2];
                    pixels[i] = 16 + ((47*r + 157*g + 16*b + 128) >> 8);
                    if ((y | col) & 1) continue;
                    int uv = (height + y / 2) * width + col;
                    pixels[uv] = 128 + ((-26*r - 87*g + 113*b + 128) >> 8);
                    pixels[uv+1] = 128 + ((112*r - 102*g - 10*b + 128) >> 8);
                }
            }
        });
    }

    bool page(uint8_t op, uint8_t id) {
        if (id >= pages.size() || pixels.empty()) return false;
        if (op == 's') pages[id] = pixels;
        else if (op == 'r' && !pages[id].empty()) pixels = pages[id];
        else return false;
        return true;
    }

    // Limited-range BT.709 NV12 to opaque RGBA for the XComponent window.
    void draw(uint8_t *dst, int stride) const {
        for (int y = 0; y < height; ++y) {
            const auto *uv = pixels.data() + (height + y / 2) * width;
            for (int x = 0; x < width; ++x) {
                int l = 298 * (pixels[y * width + x] - 16) + 128;
                int u = uv[x & ~1] - 128, v = uv[x | 1] - 128;
                dst[4*x] = std::clamp((l + 459*v) >> 8, 0, 255);
                dst[4*x+1] = std::clamp((l - 55*u - 136*v) >> 8, 0, 255);
                dst[4*x+2] = std::clamp((l + 541*u) >> 8, 0, 255);
                dst[4*x+3] = 255;
            }
            dst += stride;
        }
    }
};
