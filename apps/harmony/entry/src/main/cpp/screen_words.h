#pragma once

#include <cstdint>
#include <string>
#include <vector>
#include <zlib.h>

// Words.swift sends raw DEFLATE followed by a 1:8 JPEG. Reject the entire
// optional preview on malformed input, leaving the video decoder untouched.
struct ScreenWord {
    int x, y, width, height;
    uint32_t background, ink;
    std::string text;
};

struct ScreenWords {
    std::vector<ScreenWord> words;
    const uint8_t *jpeg = nullptr;
    size_t jpegSize = 0;

    bool parse(const uint8_t *body, size_t length, int width, int height) {
        auto u16 = [](const uint8_t *p) { return (p[0] << 8) | p[1]; };
        auto u32 = [&](const uint8_t *p) { return uint32_t(u16(p)) << 16 | u16(p + 2); };
        auto rgb = [&](const uint8_t *p) { return 0xff000000u | (u16(p) << 8) | p[2]; };
        if (length < 12) return false;
        uint32_t packed = u32(body), size = u32(body + 4);
        if (!packed || packed > length - 12 || packed > (1 << 22) || !size || size >= (1 << 22)) return false;
        jpeg = body + 8 + packed;
        jpegSize = length - 8 - packed;
        if (jpegSize > (1 << 20) || u16(jpeg) != 0xffd8) return false;
        std::vector<uint8_t> raw(size);
        z_stream stream{};
        stream.next_in = const_cast<uint8_t *>(body + 8);
        stream.avail_in = packed;
        stream.next_out = raw.data();
        stream.avail_out = size;
        if (inflateInit2(&stream, -MAX_WBITS) != Z_OK) return false;
        int result = inflate(&stream, Z_FINISH);
        inflateEnd(&stream);
        if (result != Z_STREAM_END || stream.total_out != size || stream.total_in != packed) return false;
        words.clear();
        // Bound painting work too: many overlapping labels can describe a
        // very large area even in a small compressed message.
        int64_t remainingArea = int64_t(width) * height * 4;
        for (size_t i = 0; i < size;) {
            if (size - i < 16 || words.size() >= 2000) return false;
            const auto *p = raw.data() + i;
            int x = u16(p), y = u16(p + 2), w = u16(p + 4), h = u16(p + 6);
            size_t n = u16(p + 8);
            if (!w || !h || x + w > width || y + h > height || n > 4000 || n > size - i - 16) return false;
            remainingArea -= int64_t(w) * h;
            if (remainingArea < 0) return false;
            words.push_back({x, y, w, h, rgb(p + 10), rgb(p + 13),
                             std::string(reinterpret_cast<const char *>(p + 16), n)});
            i += 16 + n;
        }
        return !words.empty();
    }
};
