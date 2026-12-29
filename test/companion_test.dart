import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as im;
import 'package:saber/companion/ai_client.dart';
import 'package:saber/companion/ai_settings.dart';
import 'package:saber/companion/question_mark_detector.dart';
import 'package:saber/companion/reply_placement.dart';

void main() {
  List<Offset> neatQuestionHook({double dx = 100, double dy = 100, double scale = 1}) {
    final pts = <Offset>[
      const Offset(0, 12),
      const Offset(4, 4),
      const Offset(14, 0),
      const Offset(26, 2),
      const Offset(32, 12),
      const Offset(28, 24),
      const Offset(18, 34),
      const Offset(16, 46),
      const Offset(16, 54),
    ];
    return [for (final p in pts) Offset(dx + p.dx * scale, dy + p.dy * scale)];
  }

  List<Offset> questionDot({double dx = 100, double dy = 100, double scale = 1}) {
    final pts = <Offset>[
      const Offset(16, 66),
      const Offset(17, 67),
      const Offset(16, 68),
    ];
    return [for (final p in pts) Offset(dx + p.dx * scale, dy + p.dy * scale)];
  }

  group('QuestionMarkDetector', () {
    test('detects a neat two-stroke question mark', () {
      final match = QuestionMarkDetector.detectTrailingQuestionMark([
        neatQuestionHook(),
        questionDot(),
      ]);
      expect(match, isNotNull);
      expect(match!.hookStrokeIndex, 0);
      expect(match.dotStrokeIndex, 1);
    });

    test('detects a scaled up larger question mark after earlier strokes', () {
      final earlierLine = [const Offset(10, 140), const Offset(80, 140)];
      final match = QuestionMarkDetector.detectTrailingQuestionMark([
        earlierLine,
        neatQuestionHook(dx: 120, dy: 90, scale: 2.0),
        questionDot(dx: 120, dy: 90, scale: 2.0),
      ]);
      expect(match, isNotNull);
      expect(match!.hookStrokeIndex, 1);
      expect(match.dotStrokeIndex, 2);
    });

    test('detects a slightly slanted handwritten question mark', () {
      final hook = [
        const Offset(100, 112),
        const Offset(108, 102),
        const Offset(122, 100),
        const Offset(132, 109),
        const Offset(126, 124),
        const Offset(115, 136),
        const Offset(112, 152),
      ];
      final dot = [const Offset(111, 165), const Offset(112, 166)];
      expect(
        QuestionMarkDetector.detectTrailingQuestionMark([hook, dot]),
        isNotNull,
      );
    });

    test('rejects exclamation mark (!)', () {
      final stem = [
        const Offset(100, 100),
        const Offset(100, 115),
        const Offset(100, 130),
        const Offset(100, 150),
      ];
      final dot = [const Offset(100, 165), const Offset(101, 166)];
      expect(
        QuestionMarkDetector.detectTrailingQuestionMark([stem, dot]),
        isNull,
      );
    });

    test('rejects left-curving parenthesis "(" with dot', () {
      final paren = [
        const Offset(120, 100),
        const Offset(108, 112),
        const Offset(104, 128),
        const Offset(110, 144),
        const Offset(120, 154),
      ];
      final dot = [const Offset(120, 166), const Offset(121, 167)];
      expect(
        QuestionMarkDetector.detectTrailingQuestionMark([paren, dot]),
        isNull,
      );
    });

    test('rejects closed circle "o" with dot', () {
      final circle = [
        const Offset(115, 100),
        const Offset(130, 112),
        const Offset(130, 132),
        const Offset(115, 144),
        const Offset(100, 132),
        const Offset(100, 112),
        const Offset(115, 101),
      ];
      final dot = [const Offset(115, 156), const Offset(116, 157)];
      expect(
        QuestionMarkDetector.detectTrailingQuestionMark([circle, dot]),
        isNull,
      );
    });

    test('rejects slash "/" with dot', () {
      final slash = [
        const Offset(130, 100),
        const Offset(120, 118),
        const Offset(110, 136),
        const Offset(100, 154),
      ];
      final dot = [const Offset(100, 166), const Offset(101, 167)];
      expect(
        QuestionMarkDetector.detectTrailingQuestionMark([slash, dot]),
        isNull,
      );
    });

    test('rejects hook when dot is too far below', () {
      expect(
        QuestionMarkDetector.detectTrailingQuestionMark([
          neatQuestionHook(),
          const [Offset(116, 260), Offset(117, 262)],
        ]),
        isNull,
      );
    });

    test('rejects tiny speck hook', () {
      expect(
        QuestionMarkDetector.detectTrailingQuestionMark([
          neatQuestionHook(scale: 0.15),
          questionDot(scale: 0.15),
        ]),
        isNull,
      );
    });

    test('does not match a single stroke alone', () {
      expect(
        QuestionMarkDetector.detectTrailingQuestionMark([neatQuestionHook()]),
        isNull,
      );
    });
  });

  group('ReplyPlacementPlanner', () {
    test('places reply below question when space is clear', () {
      final placement = ReplyPlacementPlanner.findPlacement(
        currentPageIndex: 0,
        questionRect: const Rect.fromLTWH(200, 100, 30, 60),
        replySize: const Size(400, 120),
        pageSizes: const [Size(1000, 1400)],
        occupiedRectsByPage: const [
          [Rect.fromLTWH(60, 100, 170, 60)],
        ],
      );
      expect(placement.pageIndex, 0);
      expect(placement.needsNewPage, isFalse);
      expect(placement.rect.top, greaterThanOrEqualTo(180));
    });

    test('slides reply down past blocking ink or image', () {
      const blocker = Rect.fromLTWH(50, 200, 500, 250);
      final placement = ReplyPlacementPlanner.findPlacement(
        currentPageIndex: 0,
        questionRect: const Rect.fromLTWH(200, 100, 30, 60),
        replySize: const Size(400, 120),
        pageSizes: const [Size(1000, 1400)],
        occupiedRectsByPage: [
          [const Rect.fromLTWH(60, 100, 170, 60), blocker],
        ],
      );
      expect(placement.pageIndex, 0);
      expect(placement.needsNewPage, isFalse);
      expect(placement.rect.top, greaterThan(blocker.bottom));
    });

    test('uses next existing page if current page is full', () {
      final placement = ReplyPlacementPlanner.findPlacement(
        currentPageIndex: 0,
        questionRect: const Rect.fromLTWH(200, 1180, 30, 60),
        replySize: const Size(400, 220),
        pageSizes: const [Size(1000, 1400), Size(1000, 1400)],
        occupiedRectsByPage: const [
          [Rect.fromLTWH(0, 0, 1000, 1260)],
          [],
        ],
      );
      expect(placement.pageIndex, 1);
      expect(placement.needsNewPage, isFalse);
    });

    test('requests a new page when no existing page has free room', () {
      final placement = ReplyPlacementPlanner.findPlacement(
        currentPageIndex: 0,
        questionRect: const Rect.fromLTWH(200, 1200, 30, 60),
        replySize: const Size(400, 220),
        pageSizes: const [Size(1000, 1400)],
        occupiedRectsByPage: const [
          [Rect.fromLTWH(0, 0, 1000, 1300)],
        ],
      );
      expect(placement.pageIndex, 1);
      expect(placement.needsNewPage, isTrue);
    });

    test('computeCaptureRect expands to include nearby picture above question', () {
      const pictureRect = Rect.fromLTWH(80, 120, 400, 300);
      final capture = ReplyPlacementPlanner.computeCaptureRect(
        questionRect: const Rect.fromLTWH(600, 500, 30, 60),
        pageSize: const Size(1000, 1400),
        occupiedRects: [pictureRect],
      );
      expect(capture.top, lessThanOrEqualTo(pictureRect.top));
      expect(capture.bottom, greaterThanOrEqualTo(560));
    });
  });

  group('CompanionAiConfig & CompanionAiClient', () {
    test('defaults to Gemini and redacts API key from messages', () {
      const config = CompanionAiConfig(
        enabled: true,
        provider: CompanionProvider.gemini,
        model: '',
        apiKey: 'secret-test-key-12345',
      );
      expect(config.effectiveModel, 'gemini-2.5-flash');
      expect(
        config.sanitizeMessage('Error with key secret-test-key-12345 failed'),
        isNot(contains('secret-test-key-12345')),
      );
    });

    test('sends Gemini key in header (not URL) and parses reply', () async {
      late http.Request capturedRequest;
      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Haan, yeh 4 hai!'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final client = CompanionAiClient(httpClient: mockClient);
      const config = CompanionAiConfig(
        enabled: true,
        provider: CompanionProvider.gemini,
        model: 'gemini-2.5-flash',
        apiKey: 'my-secret-gemini-key',
      );

      final image = im.Image(width: 20, height: 20);
      final png = Uint8List.fromList(im.encodePng(image));
      final reply = await client.askWithImage(config: config, imageBytes: png);

      expect(reply, 'Haan, yeh 4 hai!');
      expect(capturedRequest.url.toString(), isNot(contains('my-secret-gemini-key')));
      expect(capturedRequest.headers['x-goog-api-key'], 'my-secret-gemini-key');
      client.dispose();
    });

    test('compresses large images to smaller JPEG bytes', () {
      final large = im.Image(width: 2400, height: 1800);
      im.fill(large, color: im.ColorRgb8(245, 245, 245));
      final rawPng = Uint8List.fromList(im.encodePng(large));
      final compressed = CompanionAiClient.compressImageForUpload(rawPng);
      final decoded = im.decodeImage(compressed);
      expect(decoded, isNotNull);
      expect(decoded!.width, lessThanOrEqualTo(1024));
      expect(decoded.height, lessThanOrEqualTo(1024));
    });

    test('returns friendly error without leaking key on 401', () async {
      final mockClient = MockClient((_) async => http.Response('denied', 401));
      final client = CompanionAiClient(httpClient: mockClient);
      const config = CompanionAiConfig(
        enabled: true,
        provider: CompanionProvider.gemini,
        model: 'gemini-2.5-flash',
        apiKey: 'never-leak-this-key',
      );
      await expectLater(
        () => client.testConnection(config),
        throwsA(
          isA<CompanionAiException>().having(
            (e) => e.message,
            'message',
            allOf(contains('401'), isNot(contains('never-leak-this-key'))),
          ),
        ),
      );
      client.dispose();
    });
  });
}
