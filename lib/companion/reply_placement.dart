import 'dart:math';
import 'dart:ui';

/// Calculated location where an AI reply should be placed without covering
/// existing strokes, pictures, or text.
class ReplyPlacement {
  const ReplyPlacement({
    required this.pageIndex,
    required this.rect,
    required this.needsNewPage,
  });

  final int pageIndex;
  final Rect rect;
  final bool needsNewPage;
}

class ReplyPlacementPlanner {
  const ReplyPlacementPlanner._();

  static const double defaultMargin = 32;
  static const double defaultGap = 20;

  /// Finds the first non-overlapping slot below [questionRect] on
  /// [currentPageIndex]. If no room remains, scans following pages in
  /// [occupiedRectsByPage] from the top margin. If none fit, requests a new page.
  static ReplyPlacement findPlacement({
    required int currentPageIndex,
    required Rect questionRect,
    required Size replySize,
    required List<Size> pageSizes,
    required List<List<Rect>> occupiedRectsByPage,
    double margin = defaultMargin,
    double gap = defaultGap,
  }) {
    final currentPageSize = pageSizes[currentPageIndex];
    final clampedWidth = min(replySize.width, currentPageSize.width - margin * 2);
    final left = _pickLeft(
      pageWidth: currentPageSize.width,
      replyWidth: clampedWidth,
      questionRect: questionRect,
      margin: margin,
    );

    final samePageTop = _findFreeY(
      startY: questionRect.bottom + gap,
      left: left,
      replySize: Size(clampedWidth, replySize.height),
      pageHeight: currentPageSize.height,
      occupied: occupiedRectsByPage[currentPageIndex],
      margin: margin,
      gap: gap,
    );
    if (samePageTop != null) {
      return ReplyPlacement(
        pageIndex: currentPageIndex,
        rect: Rect.fromLTWH(left, samePageTop, clampedWidth, replySize.height),
        needsNewPage: false,
      );
    }

    // Check subsequent existing pages.
    for (var i = currentPageIndex + 1; i < pageSizes.length; i++) {
      final pageSize = pageSizes[i];
      final nextWidth = min(replySize.width, pageSize.width - margin * 2);
      final nextTop = _findFreeY(
        startY: margin,
        left: margin,
        replySize: Size(nextWidth, replySize.height),
        pageHeight: pageSize.height,
        occupied: occupiedRectsByPage[i],
        margin: margin,
        gap: gap,
      );
      if (nextTop != null) {
        return ReplyPlacement(
          pageIndex: i,
          rect: Rect.fromLTWH(margin, nextTop, nextWidth, replySize.height),
          needsNewPage: false,
        );
      }
    }

    // No free room on existing pages: place at top of a brand-new page.
    final newPageIndex = currentPageIndex + 1;
    final newWidth = min(replySize.width, currentPageSize.width - margin * 2);
    return ReplyPlacement(
      pageIndex: newPageIndex,
      rect: Rect.fromLTWH(margin, margin, newWidth, replySize.height),
      needsNewPage: true,
    );
  }

  static double _pickLeft({
    required double pageWidth,
    required double replyWidth,
    required Rect questionRect,
    required double margin,
  }) {
    final maxLeft = max(margin, pageWidth - margin - replyWidth);
    // Align comfortably near the left margin so long replies stay easy to read.
    final preferred = questionRect.left - replyWidth * 0.6;
    return preferred.clamp(margin, maxLeft);
  }

  static double? _findFreeY({
    required double startY,
    required double left,
    required Size replySize,
    required double pageHeight,
    required List<Rect> occupied,
    required double margin,
    required double gap,
  }) {
    var y = max(margin, startY);
    final maxBottom = pageHeight - margin;

    // Guard against pathological loops while jumping past overlapping rects.
    for (var attempt = 0; attempt < 200; attempt++) {
      if (y + replySize.height > maxBottom) return null;
      final candidate = Rect.fromLTWH(
        left,
        y,
        replySize.width,
        replySize.height,
      );

      Rect? blocker;
      for (final rect in occupied) {
        if (rect.inflate(gap * 0.4).overlaps(candidate)) {
          if (blocker == null || rect.bottom > blocker.bottom) {
            blocker = rect;
          }
        }
      }
      if (blocker == null) return y;
      y = blocker.bottom + gap;
    }
    return null;
  }

  /// Computes the crop rectangle covering the question and nearby context
  /// (including imported pictures and drawings above or beside the "?").
  static Rect computeCaptureRect({
    required Rect questionRect,
    required Size pageSize,
    required List<Rect> occupiedRects,
    double contextAbove = 480,
    double contextBelow = 80,
    double padding = 40,
  }) {
    final bandTop = max(0.0, questionRect.top - contextAbove);
    final bandBottom = min(pageSize.height, questionRect.bottom + contextBelow);

    var top = bandTop;
    var bottom = bandBottom;
    for (final rect in occupiedRects) {
      final overlapsVerticalWindow =
          rect.bottom >= bandTop && rect.top <= bandBottom;
      if (overlapsVerticalWindow) {
        top = min(top, max(0.0, rect.top - padding));
        bottom = max(bottom, min(pageSize.height, rect.bottom + padding));
      }
    }

    // Always include full width so questions written across the page and
    // adjacent diagrams/photos are never cut off mid-sentence.
    final clampedTop = top.clamp(0.0, max(0.0, pageSize.height - 1)).toDouble();
    final clampedBottom = bottom
        .clamp(clampedTop + 1, pageSize.height)
        .toDouble();
    return Rect.fromLTRB(0, clampedTop, pageSize.width, clampedBottom);
  }
}
