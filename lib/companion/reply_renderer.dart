import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class RenderedAiReply {
  const RenderedAiReply({
    required this.pngBytes,
    required this.logicalSize,
    required this.pixelSize,
  });

  final Uint8List pngBytes;
  final Size logicalSize;
  final Size pixelSize;
}

/// Renders AI reply text into a crisp PNG image styled in a handwriting font
/// (`Dekko`, bundled with Saber under OFL and covering both Devanagari Hindi
/// and Latin English/Hinglish) and a distinct blue ink color so it stands
/// apart from the user's own ink.
class AiReplyRenderer {
  const AiReplyRenderer._();

  static const String defaultFontFamily = 'Dekko';
  static const Color replyInkColor = Color(0xFF1565C0); // deep blue pen ink
  static const Color accentBarColor = Color(0xFF1976D2);
  static const Color cardFillColor = Color(0xFFF3F8FF);
  static const Color cardBorderColor = Color(0xFFD0E3FA);

  static Future<RenderedAiReply> render({
    required String text,
    required double maxLogicalWidth,
    double fontSize = 26,
    double pixelRatio = 2.0,
  }) async {
    const paddingLeft = 24.0;
    const paddingRight = 18.0;
    const paddingVertical = 14.0;
    const accentBarWidth = 5.0;
    const labelBottomGap = 4.0;

    final safeMaxWidth = max(220.0, maxLogicalWidth);
    final innerMaxWidth = max(120.0, safeMaxWidth - paddingLeft - paddingRight);

    final headerPainter = TextPainter(
      text: const TextSpan(
        text: 'Companion',
        style: TextStyle(
          fontFamily: defaultFontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: accentBarColor,
          height: 1.15,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: innerMaxWidth);

    final bodyPainter = TextPainter(
      text: TextSpan(
        text: text.trim(),
        style: TextStyle(
          fontFamily: defaultFontFamily,
          // System fallback handles any script characters not in Dekko.
          fontSize: fontSize,
          color: replyInkColor,
          height: 1.32,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: innerMaxWidth);

    final contentWidth = max(headerPainter.width, bodyPainter.width);
    final logicalWidth = (contentWidth + paddingLeft + paddingRight)
        .clamp(220.0, safeMaxWidth);
    final logicalHeight =
        paddingVertical +
        headerPainter.height +
        labelBottomGap +
        bodyPainter.height +
        paddingVertical;

    final pixelWidth = (logicalWidth * pixelRatio).ceil();
    final pixelHeight = (logicalHeight * pixelRatio).ceil();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.scale(pixelRatio, pixelRatio);

    final cardRect = Rect.fromLTWH(0, 0, logicalWidth, logicalHeight);
    final rrect = RRect.fromRectAndRadius(cardRect, const Radius.circular(14));

    canvas.drawRRect(rrect, Paint()..color = cardFillColor);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = cardBorderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Subtle left accent bar to distinguish AI replies from user handwriting.
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(0, 0, accentBarWidth + 2, logicalHeight),
        topLeft: const Radius.circular(14),
        bottomLeft: const Radius.circular(14),
      ),
      Paint()..color = accentBarColor,
    );

    headerPainter.paint(canvas, const Offset(paddingLeft, paddingVertical));
    bodyPainter.paint(
      canvas,
      Offset(paddingLeft, paddingVertical + headerPainter.height + labelBottomGap),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(pixelWidth, pixelHeight);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();

    final pngBytes = byteData!.buffer.asUint8List();
    return RenderedAiReply(
      pngBytes: pngBytes,
      logicalSize: Size(logicalWidth, logicalHeight),
      pixelSize: Size(pixelWidth.toDouble(), pixelHeight.toDouble()),
    );
  }
}
