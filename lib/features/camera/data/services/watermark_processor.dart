import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../../../core/constants/tracking_defaults.dart';
import '../../domain/entities/photo_capture_models.dart';
import '../../domain/services/i_watermark_processor.dart';
import '../../domain/services/watermark_text_formatter.dart';

/// Xử lý ảnh JPEG trong `Isolate.run`: xoay theo EXIF, thu nhỏ nếu cạnh dài > 1920px,
/// vẽ nền tối bán trong suốt ở đáy ảnh và in dấu Watermark tiếng Việt (`Vĩ độ` / `Kinh độ` + Thời gian).
class WatermarkProcessor implements IWatermarkProcessor {
  const WatermarkProcessor();

  @override
  Future<({Uint8List jpegBytes, String watermarkText})> applyWatermark({
    required Uint8List sourceJpegBytes,
    required WatermarkPayload payload,
  }) async {
    final String watermarkText = WatermarkTextFormatter.format(payload);
    final Uint8List encoded = await Isolate.run(
      () => _processImageInIsolate(
        sourceJpegBytes: sourceJpegBytes,
        watermarkText: watermarkText,
        maxDimensionPx: TrackingDefaults.maxPhotoDimensionPx,
        jpegQuality: TrackingDefaults.jpegQuality,
      ),
    );
    return (jpegBytes: encoded, watermarkText: watermarkText);
  }
}

Uint8List _processImageInIsolate({
  required Uint8List sourceJpegBytes,
  required String watermarkText,
  required int maxDimensionPx,
  required int jpegQuality,
}) {
  final img.Image? decoded = img.decodeImage(sourceJpegBytes);
  if (decoded == null) {
    throw const PhotoProcessingException();
  }

  // 1. Xoay pixel đúng hướng trước khi đo kích thước / đóng dấu.
  img.Image canvas = img.bakeOrientation(decoded);

  // 2. Chỉ thu nhỏ nếu cạnh dài > maxDimensionPx (1920px), tuyệt đối không phóng to ảnh nhỏ hơn.
  final int longEdge = math.max(canvas.width, canvas.height);
  if (longEdge > maxDimensionPx) {
    if (canvas.width >= canvas.height) {
      canvas = img.copyResize(
        canvas,
        width: maxDimensionPx,
        interpolation: img.Interpolation.linear,
      );
    } else {
      canvas = img.copyResize(
        canvas,
        height: maxDimensionPx,
        interpolation: img.Interpolation.linear,
      );
    }
  }

  // 3. Mở rộng font BitmapFont tích hợp để hỗ trợ đủ ký tự tiếng Việt của Watermark (đ, ĩ, ộ, Đ, Ĩ, Ộ).
  final List<img.BitmapFont> candidates = <img.BitmapFont>[
    _ensureVietnameseWatermarkGlyphs(img.arial48),
    _ensureVietnameseWatermarkGlyphs(img.arial24),
    _ensureVietnameseWatermarkGlyphs(img.arial14),
  ];

  final List<String> lines = watermarkText.split('\n');
  final int paddingX = math.max(12, (canvas.width * 0.018).round());
  final int maxAllowedWidth = math.max(1, canvas.width - (paddingX * 2));

  img.BitmapFont selectedFont = candidates.last;
  for (final img.BitmapFont font in candidates) {
    final int widestLine = _measureWidestLine(font, lines);
    if (widestLine <= maxAllowedWidth) {
      selectedFont = font;
      break;
    }
  }

  final int lineHeight = selectedFont.lineHeight > 0
      ? selectedFont.lineHeight
      : selectedFont.size;
  final int paddingY = math.max(8, (lineHeight * 0.35).round());
  final int textBlockHeight = lineHeight * lines.length;
  final int bannerHeight = math.min(
    canvas.height,
    textBlockHeight + (paddingY * 2),
  );
  final int bannerTop = math.max(0, canvas.height - bannerHeight);

  // 4. Vẽ dải nền đen bán trong suốt ở cạnh dưới ảnh.
  img.fillRect(
    canvas,
    x1: 0,
    y1: bannerTop,
    x2: canvas.width - 1,
    y2: canvas.height - 1,
    color: img.ColorRgba8(0, 0, 0, 170),
    alphaBlend: true,
  );

  // 5. Vẽ chữ trắng rõ nét lên dải nền (CHỈ Vĩ độ, Kinh độ & Ngày/Giờ).
  img.drawString(
    canvas,
    watermarkText,
    font: selectedFont,
    x: paddingX,
    y: bannerTop + paddingY,
    color: img.ColorRgba8(255, 255, 255, 255),
  );

  return Uint8List.fromList(img.encodeJpg(canvas, quality: jpegQuality));
}

int _measureWidestLine(img.BitmapFont font, List<String> lines) {
  int widest = 0;
  for (final String line in lines) {
    int width = 0;
    for (final int unit in line.codeUnits) {
      final img.BitmapFontCharacter? ch = font.characters[unit];
      width += ch != null ? ch.xAdvance : (font.base ~/ 2);
    }
    if (width > widest) {
      widest = width;
    }
  }
  return widest;
}

img.BitmapFont _ensureVietnameseWatermarkGlyphs(img.BitmapFont font) {
  // 'đ' (U+0111)
  if (!font.characters.containsKey(0x0111)) {
    final img.BitmapFontCharacter? baseD = font.characters[0x64]; // 'd'
    if (baseD != null) {
      font.characters[0x0111] = _synthesizeLowerDStroke(baseD);
    }
  }

  // 'Đ' (U+0110)
  if (!font.characters.containsKey(0x0110)) {
    final img.BitmapFontCharacter? baseCapD = font.characters[0x44]; // 'D'
    if (baseCapD != null) {
      font.characters[0x0110] = _synthesizeUpperDStroke(baseCapD);
    }
  }

  // 'ĩ' (U+0129)
  if (!font.characters.containsKey(0x0129)) {
    final img.BitmapFontCharacter? baseI = font.characters[0x69]; // 'i'
    if (baseI != null) {
      font.characters[0x0129] = _synthesizeLowerITilde(baseI, font);
    }
  }

  // 'Ĩ' (U+0128)
  if (!font.characters.containsKey(0x0128)) {
    final img.BitmapFontCharacter? baseCapI = font.characters[0x49]; // 'I'
    if (baseCapI != null) {
      font.characters[0x0128] = _synthesizeUpperITilde(baseCapI, font);
    }
  }

  // 'ộ' (U+1ED9)
  if (!font.characters.containsKey(0x1ED9)) {
    final img.BitmapFontCharacter? baseO = font.characters[0x6F]; // 'o'
    if (baseO != null) {
      font.characters[0x1ED9] = _synthesizeOCircumflexDot(0x1ED9, baseO);
    }
  }

  // 'Ộ' (U+1ED8)
  if (!font.characters.containsKey(0x1ED8)) {
    final img.BitmapFontCharacter? baseCapO = font.characters[0x4F]; // 'O'
    if (baseCapO != null) {
      font.characters[0x1ED8] = _synthesizeOCircumflexDot(0x1ED8, baseCapO);
    }
  }

  return font;
}

img.BitmapFontCharacter _synthesizeLowerDStroke(img.BitmapFontCharacter baseD) {
  final int extraRight = math.max(1, (baseD.width / 8).round());
  final int w = baseD.width + extraRight;
  final int h = baseD.height;
  final img.BitmapFontCharacter glyph = img.BitmapFontCharacter(
    0x0111,
    w,
    h,
    baseD.xOffset,
    baseD.yOffset,
    baseD.xAdvance,
    baseD.page,
    baseD.channel,
  );
  _copyCharPixels(baseD.image, glyph.image, dx: 0, dy: 0);

  final int barY = math.max(1, (h * 0.24).round());
  final int barThickness = math.max(1, (h / 11).round());
  final int startX = math.max(0, (baseD.width * 0.45).round());
  final int endX = w - 1;
  _fillWhiteAlphaRect(
    glyph.image,
    x1: startX,
    y1: barY,
    x2: endX,
    y2: math.min(h - 1, barY + barThickness - 1),
  );
  return glyph;
}

img.BitmapFontCharacter _synthesizeUpperDStroke(
  img.BitmapFontCharacter baseCapD,
) {
  final int extraLeft = math.max(1, (baseCapD.width / 10).round());
  final int w = baseCapD.width + extraLeft;
  final int h = baseCapD.height;
  final img.BitmapFontCharacter glyph = img.BitmapFontCharacter(
    0x0110,
    w,
    h,
    math.max(0, baseCapD.xOffset - extraLeft),
    baseCapD.yOffset,
    baseCapD.xAdvance,
    baseCapD.page,
    baseCapD.channel,
  );
  _copyCharPixels(baseCapD.image, glyph.image, dx: extraLeft, dy: 0);

  final int barY = (h * 0.48).round();
  final int barThickness = math.max(1, (h / 11).round());
  final int endX = math.min(w - 1, extraLeft + (baseCapD.width * 0.42).round());
  _fillWhiteAlphaRect(
    glyph.image,
    x1: 0,
    y1: barY,
    x2: endX,
    y2: math.min(h - 1, barY + barThickness - 1),
  );
  return glyph;
}

img.BitmapFontCharacter _synthesizeLowerITilde(
  img.BitmapFontCharacter baseI,
  img.BitmapFont font,
) {
  final int tildeW = math.max(baseI.width + 4, (font.lineHeight * 0.34).round());
  final int w = math.max(baseI.width, tildeW);
  final int h = baseI.height;
  final int stemDx = ((w - baseI.width) / 2).floor();
  final int newXOffset = math.max(0, baseI.xOffset - stemDx);
  final int newXAdvance = math.max(baseI.xAdvance, w + 1);

  final img.BitmapFontCharacter glyph = img.BitmapFontCharacter(
    0x0129,
    w,
    h,
    newXOffset,
    baseI.yOffset,
    newXAdvance,
    baseI.page,
    baseI.channel,
  );

  // Sao chép phần thân chữ 'i' từ dưới dấu chấm (khoảng 30% chiều cao trở xuống).
  final int stemStartY = math.max(2, (h * 0.28).round());
  for (int y = stemStartY; y < baseI.height; y++) {
    for (int x = 0; x < baseI.width; x++) {
      final int dstX = x + stemDx;
      if (dstX >= 0 && dstX < w) {
        glyph.image.setPixel(dstX, y, baseI.image.getPixel(x, y));
      }
    }
  }

  // Vẽ dấu ngã (~) rõ nét ở vùng đỉnh phía trên thân chữ 'i'.
  final int tildeH = math.max(2, stemStartY - 1);
  _drawTilde(glyph.image, width: w, topY: 0, height: tildeH);
  return glyph;
}

img.BitmapFontCharacter _synthesizeUpperITilde(
  img.BitmapFontCharacter baseCapI,
  img.BitmapFont font,
) {
  final int tildeH = math.max(3, (baseCapI.height * 0.18).round());
  final int gap = math.max(1, (baseCapI.height * 0.06).round());
  final int tildeW = math.max(baseCapI.width + 4, (font.lineHeight * 0.34).round());
  final int w = math.max(baseCapI.width, tildeW);
  final int extraTop = tildeH + gap;
  final int h = baseCapI.height + extraTop;
  final int stemDx = ((w - baseCapI.width) / 2).floor();

  final img.BitmapFontCharacter glyph = img.BitmapFontCharacter(
    0x0128,
    w,
    h,
    math.max(0, baseCapI.xOffset - stemDx),
    math.max(0, baseCapI.yOffset - extraTop),
    math.max(baseCapI.xAdvance, w + 1),
    baseCapI.page,
    baseCapI.channel,
  );
  _copyCharPixels(baseCapI.image, glyph.image, dx: stemDx, dy: extraTop);
  _drawTilde(glyph.image, width: w, topY: 0, height: tildeH);
  return glyph;
}

img.BitmapFontCharacter _synthesizeOCircumflexDot(
  int codePoint,
  img.BitmapFontCharacter baseO,
) {
  final int caretH = math.max(3, (baseO.height * 0.36).round());
  final int gapTop = math.max(1, (baseO.height * 0.10).round());
  final int gapBottom = math.max(1, (baseO.height * 0.10).round());
  final int dotSize = math.max(2, (baseO.height * 0.16).round());

  final int extraTop = caretH + gapTop;
  final int newYOffset = math.max(0, baseO.yOffset - extraTop);
  final int oTop = baseO.yOffset - newYOffset;

  final int w = baseO.width;
  final int h = oTop + baseO.height + gapBottom + dotSize;

  final img.BitmapFontCharacter glyph = img.BitmapFontCharacter(
    codePoint,
    w,
    h,
    baseO.xOffset,
    newYOffset,
    baseO.xAdvance,
    baseO.page,
    baseO.channel,
  );

  // 1. Thân chữ 'o' / 'O'
  _copyCharPixels(baseO.image, glyph.image, dx: 0, dy: oTop);

  // 2. Dấu mũ (^) căn giữa phía trên chữ 'o'
  final int caretTop = math.max(0, oTop - gapTop - caretH);
  final int caretWidth = math.max(4, (w * 0.65).round());
  final int caretLeft = ((w - caretWidth) / 2).floor();
  final int stroke = math.max(1, (baseO.height / 11).round());
  final int centerX = caretLeft + (caretWidth ~/ 2);

  for (int row = 0; row < caretH; row++) {
    final double t = caretH == 1 ? 0.0 : row / (caretH - 1);
    final int halfSpan = (t * (caretWidth / 2)).round();
    final int lx = (centerX - halfSpan).clamp(0, w - 1);
    final int rx = (centerX + halfSpan).clamp(0, w - 1);
    for (int s = 0; s < stroke; s++) {
      final int py = (caretTop + row).clamp(0, h - 1);
      _setWhitePixel(glyph.image, (lx + s).clamp(0, w - 1), py);
      _setWhitePixel(glyph.image, (rx - s).clamp(0, w - 1), py);
    }
  }

  // 3. Dấu nặng (.) căn giữa phía dưới chữ 'o'
  final int dotLeft = ((w - dotSize) / 2).floor();
  final int dotTop = oTop + baseO.height + gapBottom;
  _fillWhiteAlphaRect(
    glyph.image,
    x1: dotLeft,
    y1: dotTop,
    x2: math.min(w - 1, dotLeft + dotSize - 1),
    y2: math.min(h - 1, dotTop + dotSize - 1),
  );

  return glyph;
}

void _drawTilde(
  img.Image target, {
  required int width,
  required int topY,
  required int height,
}) {
  final int stroke = math.max(1, (height / 2).round());
  final int midY = topY + (height ~/ 2);
  for (int x = 0; x < width; x++) {
    final double phase = width <= 1 ? 0.0 : (x / (width - 1)) * (2.0 * math.pi);
    final int offset = (-math.sin(phase) * (height / 2.2)).round();
    for (int s = 0; s < stroke; s++) {
      final int py = (midY + offset + s).clamp(0, target.height - 1);
      _setWhitePixel(target, x, py);
    }
  }
}

void _copyCharPixels(
  img.Image src,
  img.Image dst, {
  required int dx,
  required int dy,
}) {
  for (int y = 0; y < src.height; y++) {
    final int targetY = y + dy;
    if (targetY < 0 || targetY >= dst.height) continue;
    for (int x = 0; x < src.width; x++) {
      final int targetX = x + dx;
      if (targetX < 0 || targetX >= dst.width) continue;
      dst.setPixel(targetX, targetY, src.getPixel(x, y));
    }
  }
}

void _fillWhiteAlphaRect(
  img.Image target, {
  required int x1,
  required int y1,
  required int x2,
  required int y2,
}) {
  final int sx = math.max(0, x1);
  final int sy = math.max(0, y1);
  final int ex = math.min(target.width - 1, x2);
  final int ey = math.min(target.height - 1, y2);
  for (int y = sy; y <= ey; y++) {
    for (int x = sx; x <= ex; x++) {
      _setWhitePixel(target, x, y);
    }
  }
}

void _setWhitePixel(img.Image target, int x, int y) {
  if (x < 0 || x >= target.width || y < 0 || y >= target.height) return;
  target.setPixelRgba(x, y, 255, 255, 255, 255);
}
