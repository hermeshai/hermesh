#include "screen_parts.h"
#include "screen_words.h"
#include <cmath>
#include <memory>
#include <multimedia/image_framework/image/image_source_native.h>
#include <multimedia/image_framework/image/pixelmap_native.h>
#include <native_drawing/drawing_bitmap.h>
#include <native_drawing/drawing_brush.h>
#include <native_drawing/drawing_canvas.h>
#include <native_drawing/drawing_font_collection.h>
#include <native_drawing/drawing_rect.h>
#include <native_drawing/drawing_text_typography.h>

namespace {
bool background(const ScreenWords &words, int width, int height, std::vector<uint8_t> &rgba) {
    OH_ImageSourceNative *source = nullptr;
    OH_ImageSource_Info *info = nullptr;
    OH_DecodingOptions *opts = nullptr;
    OH_PixelmapNative *map = nullptr;
    uint32_t w = 0, h = 0;
    Image_Size size{uint32_t(width), uint32_t(height)};
    size_t bytes = rgba.size();
    bool ok = OH_ImageSourceNative_CreateFromData(const_cast<uint8_t *>(words.jpeg), words.jpegSize, &source) == IMAGE_SUCCESS &&
              OH_ImageSourceInfo_Create(&info) == IMAGE_SUCCESS &&
              OH_ImageSourceNative_GetImageInfo(source, 0, info) == IMAGE_SUCCESS &&
              OH_ImageSourceInfo_GetWidth(info, &w) == IMAGE_SUCCESS && w == size.width / 8 &&
              OH_ImageSourceInfo_GetHeight(info, &h) == IMAGE_SUCCESS && h == size.height / 8 &&
              OH_DecodingOptions_Create(&opts) == IMAGE_SUCCESS &&
              OH_DecodingOptions_SetPixelFormat(opts, PIXEL_FORMAT_RGBA_8888) == IMAGE_SUCCESS &&
              OH_DecodingOptions_SetDesiredSize(opts, &size) == IMAGE_SUCCESS &&
              OH_ImageSourceNative_CreatePixelmap(source, opts, &map) == IMAGE_SUCCESS &&
              OH_PixelmapNative_ReadPixels(map, rgba.data(), &bytes) == IMAGE_SUCCESS && bytes == rgba.size();
    if (map) OH_PixelmapNative_Release(map);
    if (opts) OH_DecodingOptions_Release(opts);
    if (info) OH_ImageSourceInfo_Release(info);
    if (source) OH_ImageSourceNative_Release(source);
    return ok;
}

template<class T> auto owned(T *p, void (*destroy)(T *)) {
    return std::unique_ptr<T, decltype(destroy)>(p, destroy);
}

bool paint(const ScreenWords &words, int width, int height, std::vector<uint8_t> &rgba) {
    OH_Drawing_Image_Info format{width, height, COLOR_FORMAT_RGBA_8888, ALPHA_FORMAT_OPAQUE};
    auto bitmap = owned(OH_Drawing_BitmapCreateFromPixels(&format, rgba.data(), width * 4), OH_Drawing_BitmapDestroy);
    auto canvas = owned(OH_Drawing_CanvasCreate(), OH_Drawing_CanvasDestroy);
    auto brush = owned(OH_Drawing_BrushCreate(), OH_Drawing_BrushDestroy);
    auto fonts = owned(OH_Drawing_CreateFontCollection(), OH_Drawing_DestroyFontCollection);
    auto style = owned(OH_Drawing_CreateTypographyStyle(), OH_Drawing_DestroyTypographyStyle);
    auto text = owned(OH_Drawing_CreateTextStyle(), OH_Drawing_DestroyTextStyle);
    if (!bitmap || !canvas || !brush || !fonts || !style || !text) return false;
    OH_Drawing_CanvasBind(canvas.get(), bitmap.get());
    OH_Drawing_SetTypographyTextAlign(style.get(), TEXT_ALIGN_LEFT);
    for (const auto &word : words.words) {
        auto rect = owned(OH_Drawing_RectCreate(word.x, word.y, word.x + word.width, word.y + word.height),
                          OH_Drawing_RectDestroy);
        auto handler = owned(OH_Drawing_CreateTypographyHandler(style.get(), fonts.get()), OH_Drawing_DestroyTypographyHandler);
        if (!handler || !rect) return false;
        OH_Drawing_SetTextStyleColor(text.get(), word.ink);
        OH_Drawing_SetTextStyleFontSize(text.get(), std::min(96., word.height * .78));
        OH_Drawing_TypographyHandlerPushTextStyle(handler.get(), text.get());
        OH_Drawing_TypographyHandlerAddText(handler.get(), word.text.c_str());
        auto line = owned(OH_Drawing_CreateTypography(handler.get()), OH_Drawing_DestroyTypography);
        if (!line) return false;
        OH_Drawing_TypographyLayout(line.get(), word.width);
        double wide = OH_Drawing_TypographyGetMaxIntrinsicWidth(line.get());
        double sx = std::min(1.15, word.width / std::max(1., wide));
        if (wide > word.width * 1.7 && word.height >= 30) {
            // Leave more room for wrapping in a paragraph than in a single-line label.
            sx = std::min(1., std::sqrt(word.width / wide));
        }
        OH_Drawing_TypographyLayout(line.get(), word.width / sx + 1);
        double tall = OH_Drawing_TypographyGetHeight(line.get());
        double sy = std::min(1., word.height / std::max(1., tall));
        OH_Drawing_CanvasSave(canvas.get());
        OH_Drawing_BrushSetColor(brush.get(), word.background);
        OH_Drawing_CanvasAttachBrush(canvas.get(), brush.get());
        OH_Drawing_CanvasDrawRect(canvas.get(), rect.get());
        OH_Drawing_CanvasDetachBrush(canvas.get());
        OH_Drawing_CanvasClipRect(canvas.get(), rect.get(), INTERSECT, false);
        OH_Drawing_CanvasTranslate(canvas.get(), word.x, word.y + (word.height - tall * sy) / 2);
        OH_Drawing_CanvasScale(canvas.get(), sx, sy);
        OH_Drawing_TypographyPaint(line.get(), canvas.get(), 0, 0);
        OH_Drawing_CanvasRestore(canvas.get());
    }
    return true;
}
} // namespace

bool ScreenParts::preview(const uint8_t *body, size_t length, uint32_t held) {
    ScreenWords words;
    if (pixels.empty() || held == 0xffffff || !words.parse(body, length, width, height)) return false;
    std::vector<uint8_t> rgba(width * height * 4);
    if (!background(words, width, height, rgba) || !paint(words, width, height, rgba)) return false;
    applyPreview(rgba.data(), held);
    return true;
}
