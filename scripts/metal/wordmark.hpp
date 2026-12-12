#pragma once
#include <CoreText/CoreText.h>
#include <CoreGraphics/CoreGraphics.h>

// One grayscale atlas, shared by the curved rear flap and the closing slate.
// CoreText handles system font fallback, including CJK lettering.
static std::vector<uint8_t> wordmark(NSString *text) {
    std::vector<uint8_t> pixels(2048 * 440, 0);
    if (!text.length) return pixels;
    CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
    CGContextRef ctx = CGBitmapContextCreate(pixels.data(), 2048, 440, 8, 2048,
                                             gray, kCGImageAlphaNone);
    CGColorSpaceRelease(gray);
    if (!ctx) { fprintf(stderr, "Could not allocate wordmark\n"); exit(3); }
    CTFontRef font = CTFontCreateWithName(CFSTR("HelveticaNeue-BoldItalic"), 400, nullptr);
    NSDictionary *styles = @{
        (__bridge NSString *)kCTFontAttributeName: (__bridge id)font,
        (__bridge NSString *)kCTForegroundColorFromContextAttributeName: @YES
    };
    NSAttributedString *label = [[NSAttributedString alloc] initWithString:text attributes:styles];
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)label);
    CGRect rect = CTLineGetBoundsWithOptions(line, kCTLineBoundsUseGlyphPathBounds);
    if (CGRectIsEmpty(rect)) { fprintf(stderr, "Empty wordmark glyphs\n"); exit(3); }
    double sx = 2022.0 / rect.size.width, sy = 416.0 / rect.size.height;
    double scale = std::min(sx, sy);
    CGContextSetGrayFillColor(ctx, 1, 1);
    CGContextTranslateCTM(ctx, 1024, 220);
    CGContextScaleCTM(ctx, std::min(scale*1.18, sx), std::min(scale*1.16, sy));
    CGContextSetTextPosition(ctx, -CGRectGetMidX(rect), -CGRectGetMidY(rect));
    CTLineDraw(line, ctx);
    CFRelease(line);
    CFRelease(font);
    CGContextRelease(ctx);
    return pixels;
}
