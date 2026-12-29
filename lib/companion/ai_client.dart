import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as im;
import 'package:saber/companion/ai_settings.dart';

class CompanionAiException implements Exception {
  const CompanionAiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CompanionAiClient {
  CompanionAiClient({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  static const Duration requestTimeout = Duration(seconds: 35);
  static const int maxUploadDimension = 1024;
  static const int jpegQuality = 78;

  static const String systemPrompt =
      'You are Companion, a friendly, concise tutor inside a handwriting notebook app. '
      'Look at the attached image of the user\'s notebook page, which may contain '
      'handwritten text, typed text, math, drawings, diagrams, or imported pictures. '
      'Answer the question that ends with "?". '
      'Important rules:\n'
      '1. Reply in the EXACT same language and script as the question. '
      'For example: English -> English; Hindi in Devanagari -> Hindi in Devanagari; '
      'Hinglish (Hindi written in English/Roman letters) -> Hinglish in Roman letters.\n'
      '2. Keep your answer clear, direct, and concise so it fits neatly under the question.\n'
      '3. Use plain text (no markdown tables or code fences) so it reads nicely in a handwriting font.\n'
      '4. If the handwriting is unclear, say so briefly and ask for a clearer writing.';

  /// Resizes and JPEG-compresses [rawImageBytes] so uploads stay small on weak
  /// mobile networks.
  static Uint8List compressImageForUpload(Uint8List rawImageBytes) {
    final decoded = im.decodeImage(rawImageBytes);
    if (decoded == null) {
      return rawImageBytes;
    }

    im.Image processed = decoded;
    final longest = decoded.width > decoded.height
        ? decoded.width
        : decoded.height;
    if (longest > maxUploadDimension) {
      if (decoded.width >= decoded.height) {
        processed = im.copyResize(decoded, width: maxUploadDimension);
      } else {
        processed = im.copyResize(decoded, height: maxUploadDimension);
      }
    }

    return Uint8List.fromList(im.encodeJpg(processed, quality: jpegQuality));
  }

  /// Sends a tiny text-only ping to verify the provider, model name, and key
  /// without sending any page image.
  Future<String> testConnection(CompanionAiConfig config) async {
    if (!config.isConfigured) {
      throw const CompanionAiException(
        'Please paste your API key first.',
      );
    }

    return switch (config.provider) {
      CompanionProvider.gemini => _callGemini(
        config: config,
        prompt: 'Reply with only: OK',
      ),
      CompanionProvider.openaiCompatible => _callOpenAiCompatible(
        config: config,
        prompt: 'Reply with only: OK',
      ),
    };
  }

  /// Sends a compressed JPEG of the question area to the configured provider.
  Future<String> askWithImage({
    required CompanionAiConfig config,
    required Uint8List imageBytes,
  }) async {
    if (!config.isConfigured) {
      throw const CompanionAiException(
        'Add your Gemini API key in Settings → Companion AI first.',
      );
    }

    final compressed = compressImageForUpload(imageBytes);
    final base64Image = base64Encode(compressed);

    return switch (config.provider) {
      CompanionProvider.gemini => _callGemini(
        config: config,
        prompt: 'Please answer the question ending with "?" in this image.',
        base64Jpeg: base64Image,
      ),
      CompanionProvider.openaiCompatible => _callOpenAiCompatible(
        config: config,
        prompt: 'Please answer the question ending with "?" in this image.',
        base64Jpeg: base64Image,
      ),
    };
  }

  Future<String> _callGemini({
    required CompanionAiConfig config,
    required String prompt,
    String? base64Jpeg,
  }) async {
    final model = config.effectiveModel;
    final uri = Uri.parse(
      '${config.effectiveBaseUrl}/models/$model:generateContent',
    );

    final parts = <Map<String, dynamic>>[
      {'text': prompt},
      if (base64Jpeg != null)
        {
          'inline_data': {
            'mime_type': 'image/jpeg',
            'data': base64Jpeg,
          },
        },
    ];

    final body = jsonEncode({
      'system_instruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': parts,
        },
      ],
      'generationConfig': {
        'temperature': 0.3,
        'maxOutputTokens': 512,
      },
    });

    final response = await _postSafely(
      uri: uri,
      headers: {
        'Content-Type': 'application/json',
        // Send API key in header (never in the URL query string).
        'x-goog-api-key': config.apiKey.trim(),
      },
      body: body,
      config: config,
    );

    final decoded = _decodeJsonMap(response.body, config);
    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw const CompanionAiException(
        'The AI returned an empty reply. Please try again.',
      );
    }

    final content = (candidates.first as Map<String, dynamic>)['content']
        as Map<String, dynamic>?;
    final outParts = content?['parts'] as List<dynamic>?;
    final textBuffer = StringBuffer();
    if (outParts != null) {
      for (final part in outParts) {
        if (part is Map<String, dynamic> && part['text'] is String) {
          textBuffer.write(part['text'] as String);
        }
      }
    }

    final text = textBuffer.toString().trim();
    if (text.isEmpty) {
      throw const CompanionAiException(
        'The AI returned an empty reply. Please try again.',
      );
    }
    return text;
  }

  Future<String> _callOpenAiCompatible({
    required CompanionAiConfig config,
    required String prompt,
    String? base64Jpeg,
  }) async {
    final uri = Uri.parse('${config.effectiveBaseUrl}/chat/completions');
    final userContent = base64Jpeg == null
        ? prompt
        : <Map<String, dynamic>>[
            {'type': 'text', 'text': prompt},
            {
              'type': 'image_url',
              'image_url': {'url': 'data:image/jpeg;base64,$base64Jpeg'},
            },
          ];

    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (config.apiKey.trim().isNotEmpty)
        'Authorization': 'Bearer ${config.apiKey.trim()}',
    };

    final body = jsonEncode({
      'model': config.effectiveModel,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': userContent},
      ],
      'temperature': 0.3,
      'max_tokens': 512,
    });

    final response = await _postSafely(
      uri: uri,
      headers: headers,
      body: body,
      config: config,
    );

    final decoded = _decodeJsonMap(response.body, config);
    final choices = decoded['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw const CompanionAiException(
        'The AI returned an empty reply. Please try again.',
      );
    }
    final message =
        (choices.first as Map<String, dynamic>)['message']
            as Map<String, dynamic>?;
    final text = (message?['content'] as String?)?.trim() ?? '';
    if (text.isEmpty) {
      throw const CompanionAiException(
        'The AI returned an empty reply. Please try again.',
      );
    }
    return text;
  }

  Future<http.Response> _postSafely({
    required Uri uri,
    required Map<String, String> headers,
    required String body,
    required CompanionAiConfig config,
  }) async {
    try {
      final response = await _httpClient
          .post(uri, headers: headers, body: body)
          .timeout(requestTimeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }

      throw CompanionAiException(
        _friendlyHttpError(response.statusCode, response.body, config),
      );
    } on TimeoutException {
      throw const CompanionAiException(
        'Slow connection — request timed out. Your ink is safe. Tap Retry.',
      );
    } on SocketException {
      throw const CompanionAiException(
        'No internet connection. Your ink is safe. Tap Retry when online.',
      );
    } on CompanionAiException {
      rethrow;
    } catch (e) {
      throw CompanionAiException(
        config.sanitizeMessage('Request failed: $e'),
      );
    }
  }

  Map<String, dynamic> _decodeJsonMap(String body, CompanionAiConfig config) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Fall through to friendly error.
    }
    throw CompanionAiException(
      config.sanitizeMessage('Unexpected reply from AI provider.'),
    );
  }

  String _friendlyHttpError(
    int statusCode,
    String body,
    CompanionAiConfig config,
  ) {
    switch (statusCode) {
      case 401:
      case 403:
        return 'API key rejected ($statusCode). Check your key in Settings → Companion AI.';
      case 404:
        return 'Model or endpoint not found (404). Check the model name in Settings.';
      case 429:
        return 'Too many requests or quota reached (429). Wait a moment and tap Retry.';
      default:
        String detail = '';
        try {
          final parsed = jsonDecode(body);
          if (parsed is Map<String, dynamic>) {
            final err = parsed['error'];
            if (err is Map<String, dynamic> && err['message'] is String) {
              detail = ': ${err['message']}';
            }
          }
        } catch (_) {}
        return config.sanitizeMessage('AI provider error ($statusCode)$detail');
    }
  }

  void dispose() {
    _httpClient.close();
  }
}
