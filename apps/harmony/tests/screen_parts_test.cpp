// Run with c++ -std=c++17 tests/screen_parts_test.cpp -lz -o /tmp/screen_parts_test && /tmp/screen_parts_test
#include "../entry/src/main/cpp/screen_parts.h"
#include "../entry/src/main/cpp/screen_words.h"
#include <cassert>

static std::vector<uint8_t> preview(std::vector<uint8_t> raw) {
    std::vector<uint8_t> body(256);
    z_stream stream{};
    assert(deflateInit2(&stream, 6, Z_DEFLATED, -MAX_WBITS, 8, Z_DEFAULT_STRATEGY) == Z_OK);
    stream.next_in = raw.data();
    stream.avail_in = raw.size();
    stream.next_out = body.data() + 8;
    stream.avail_out = body.size() - 8;
    assert(deflate(&stream, Z_FINISH) == Z_STREAM_END);
    body[3] = stream.total_out;
    body[6] = raw.size() >> 8;
    body[7] = raw.size();
    body.resize(8 + stream.total_out);
    deflateEnd(&stream);
    body.insert(body.end(), {0xff, 0xd8, 0xff, 0xd9});
    return body;
}

static void testWords() {
    std::vector<uint8_t> raw{0, 10, 0, 20, 0, 40, 0, 24, 0, 3, 255, 254, 253, 1, 2, 3, 0xe6, 0x96, 0x87};
    auto body = preview(raw);
    ScreenWords decoded;
    assert(decoded.parse(body.data(), body.size(), 80, 60));
    assert(decoded.words.size() == 1 && decoded.jpegSize == 4);
    const auto &word = decoded.words[0];
    assert(word.text == "文" && word.background == 0xfffffefd && word.ink == 0xff010203);
    assert(!decoded.parse(body.data(), body.size(), 49, 60));
    for (size_t n = 0; n < body.size(); ++n) assert(!decoded.parse(body.data(), n, 80, 60));
    body[4] = 1;
    assert(!decoded.parse(body.data(), body.size(), 80, 60));
    body[4] = 0;
    body[8] ^= 1;
    assert(!decoded.parse(body.data(), body.size(), 80, 60));
    std::vector<uint8_t> overlap;
    for (int i = 0; i < 30; ++i) overlap.insert(overlap.end(), raw.begin(), raw.end());
    auto excessive = preview(overlap);
    assert(!decoded.parse(excessive.data(), excessive.size(), 80, 60));
    raw[9]++;
    body = preview(raw);
    assert(!decoded.parse(body.data(), body.size(), 80, 60));
}

int main() {
    testWords();
    constexpr int w = 480, h = 384, stride = 512, slice = 400;
    std::vector<uint8_t> frame(stride * (slice + h/2), 128);
    std::fill_n(frame.begin(), stride * slice, 16);
    ScreenParts parts;
    assert(!parts.page('r', 0));
    assert(!parts.update(1, frame.data(), 12, w, h, stride, slice));
    assert(!parts.update(1, frame.data(), frame.size(), w, h, w-1, slice));
    assert(parts.update(0xffffff, frame.data(), frame.size(), w, h, stride, slice));
    assert(parts.page('s', 7));
    assert(!parts.page('s', 8));
    std::fill_n(frame.begin(), stride * slice, 235);
    frame[stride * slice] = 129;
    assert(parts.update(1 | (1 << 23), frame.data(), frame.size(), w, h, stride, slice));
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            bool white = (x < 256 && y < 32) || (x >= 256 && y >= h-32);
            assert(parts.pixels[y*w+x] == (white ? 235 : 16));
        }
    }
    assert(parts.pixels[w*h] == 129);
    std::vector<uint8_t> rgba(w*h*4);
    parts.draw(rgba.data(), w*4);
    assert(rgba.back() == 255 && rgba[rgba.size()-2] == 255);
    assert(parts.page('r', 7));
    parts.draw(rgba.data(), w*4);
    assert(rgba.back() == 255 && rgba[rgba.size()-2] == 0);
    std::fill(rgba.begin(), rgba.end(), 255);
    parts.applyPreview(rgba.data(), 1);
    assert(parts.pixels[0] == 16 && parts.pixels[256] >= 235);
    assert(parts.page('s', 0));
    std::fill_n(frame.begin(), stride * slice, 16);
    assert(parts.update(2, frame.data(), frame.size(), w, h, stride, slice));
    assert(parts.pixels[256] == 16 && parts.pixels.back() == 128);
    assert(parts.page('r', 0) && parts.pixels[256] >= 235);
    assert(parts.update(1, frame.data(), frame.size(), 320, 192, stride, slice));
    assert(!parts.page('r', 7));
}
