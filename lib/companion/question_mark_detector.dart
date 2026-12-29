import 'dart:math';
import 'dart:ui';

/// Result when a handwritten question mark ("?") is detected on device.
class QuestionMarkMatch {
  const QuestionMarkMatch({
    required this.hookRect,
    required this.dotRect,
    required this.fullRect,
    required this.hookStrokeIndex,
    required this.dotStrokeIndex,
  });

  final Rect hookRect;
  final Rect dotRect;
  final Rect fullRect;
  final int hookStrokeIndex;
  final int dotStrokeIndex;

  Offset get anchorPoint => Offset(fullRect.right, fullRect.center.dy);
}

/// Pure-Dart, on-device geometric detector for two-stroke handwritten "?".
///
/// Nothing is sent over the network unless this returns a non-null match.
///
/// Limitations (disclosed honestly in docs and UI):
/// - Recognizes the common two-stroke "?" (curved top hook followed by a dot).
/// - Single-stroke "?" marks are not reliably detected without ML models.
/// - Extremely slanted, tiny, or heavily overlapping strokes may miss or
///   occasionally trigger false positives (e.g. a curved "2" above a period).
class QuestionMarkDetector {
  const QuestionMarkDetector._();

  /// Minimum bounding-box height (in canvas units) for the "?" hook so specks
  /// or stray taps do not trigger AI requests.
  static const double minHookHeight = 14;

  /// Inspects the end of [strokePointsList] (each entry is a stroke's ordered
  /// points) and returns a [QuestionMarkMatch] if the last two strokes form a
  /// handwritten "?".
  static QuestionMarkMatch? detectTrailingQuestionMark(
    List<List<Offset>> strokePointsList,
  ) {
    final count = strokePointsList.length;
    if (count < 2) return null;

    final hookIndex = count - 2;
    final dotIndex = count - 1;
    final hookPoints = strokePointsList[hookIndex];
    final dotPoints = strokePointsList[dotIndex];

    return matchHookAndDot(
      hookPoints: hookPoints,
      dotPoints: dotPoints,
      hookStrokeIndex: hookIndex,
      dotStrokeIndex: dotIndex,
    );
  }

  /// Checks whether [hookPoints] followed by [dotPoints] form a "?".
  static QuestionMarkMatch? matchHookAndDot({
    required List<Offset> hookPoints,
    required List<Offset> dotPoints,
    int hookStrokeIndex = 0,
    int dotStrokeIndex = 1,
  }) {
    if (hookPoints.length < 4 || dotPoints.isEmpty) return null;

    final hookRect = boundingRect(hookPoints);
    final dotRect = boundingRect(dotPoints);

    final hookH = hookRect.height;
    final hookW = hookRect.width;
    if (hookH < minHookHeight) return null;

    // 1. Check dot is compact relative to the hook.
    final dotMaxDim = max(dotRect.width, dotRect.height);
    if (dotMaxDim > hookH * 0.38) return null;
    if (_pathLength(dotPoints) > hookH * 0.9) return null;

    // 2. Check hook proportions: reject flat lines and ultra-thin stems (!, i, |).
    if (hookW < hookH * 0.22 || hookW > hookH * 1.15) return null;
    final aspect = hookH / max(hookW, 0.001);
    if (aspect < 0.9 || aspect > 4.6) return null;

    // 3. Check dot sits beneath the hook and roughly aligned with the stem end.
    final dotCenter = dotRect.center;
    final hookEnd = hookPoints.last;
    final hookStart = hookPoints.first;

    final verticalGap = dotCenter.dy - hookRect.bottom;
    if (verticalGap < -hookH * 0.12 || verticalGap > hookH * 0.85) return null;

    final horizFromEnd = (dotCenter.dx - hookEnd.dx).abs();
    if (horizFromEnd > hookH * 0.55) return null;

    if (dotCenter.dx < hookRect.left - hookW * 0.45 ||
        dotCenter.dx > hookRect.right + hookW * 0.45) {
      return null;
    }

    // 4. Check hook starts in the upper half and finishes in the lower portion.
    if (hookStart.dy > hookRect.top + hookH * 0.55) return null;
    if (hookEnd.dy < hookRect.top + hookH * 0.65) return null;

    // 5. Reject simple straight lines (/, \, |) and closed loops (o, 0).
    final length = _pathLength(hookPoints);
    final startEndDist = (hookEnd - hookStart).distance;
    if (length < startEndDist * 1.2) return null;
    if (startEndDist < hookH * 0.28) return null;

    // 6. Verify the characteristic clockwise top-right arch of a "?".
    final rightMost = _pointWithMaxX(hookPoints);
    final topMost = _pointWithMinY(hookPoints);

    // Peak should be near the top of the stroke.
    if (topMost.point.dy > hookRect.top + hookH * 0.2) return null;

    // The rightmost bulge should occur before the final downward stem and in
    // the upper ~70% of the hook height.
    if (rightMost.point.dy > hookRect.top + hookH * 0.72) return null;
    if (rightMost.index == 0 || rightMost.index >= hookPoints.length - 1) {
      return null;
    }

    // Must bulge right relative to both the starting point and the end stem,
    // which rejects "(" and "C" (which bulge left) and vertical "i"/"!" stems.
    final rightBulgeFromStart = rightMost.point.dx - hookStart.dx;
    final rightBulgeFromEnd = rightMost.point.dx - hookEnd.dx;
    if (rightBulgeFromStart < hookW * 0.2) return null;
    if (rightBulgeFromEnd < hookW * 0.15) return null;

    // The stem must move downward after the rightmost bulge.
    if (hookEnd.dy - rightMost.point.dy < hookH * 0.22) return null;

    // The top peak should appear before the end stem.
    if (topMost.index >= hookPoints.length - 1) return null;

    final fullRect = hookRect.expandToInclude(dotRect);
    return QuestionMarkMatch(
      hookRect: hookRect,
      dotRect: dotRect,
      fullRect: fullRect,
      hookStrokeIndex: hookStrokeIndex,
      dotStrokeIndex: dotStrokeIndex,
    );
  }

  static Rect boundingRect(List<Offset> points) {
    var minX = points.first.dx;
    var maxX = points.first.dx;
    var minY = points.first.dy;
    var maxY = points.first.dy;
    for (final p in points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  static double _pathLength(List<Offset> points) {
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += (points[i] - points[i - 1]).distance;
    }
    return total;
  }

  static ({Offset point, int index}) _pointWithMaxX(List<Offset> points) {
    var bestIndex = 0;
    for (var i = 1; i < points.length; i++) {
      if (points[i].dx > points[bestIndex].dx) bestIndex = i;
    }
    return (point: points[bestIndex], index: bestIndex);
  }

  static ({Offset point, int index}) _pointWithMinY(List<Offset> points) {
    var bestIndex = 0;
    for (var i = 1; i < points.length; i++) {
      if (points[i].dy < points[bestIndex].dy) bestIndex = i;
    }
    return (point: points[bestIndex], index: bestIndex);
  }
}
