enum CompanionProvider {
  gemini(
    id: 'gemini',
    label: 'Google Gemini',
    defaultModel: 'gemini-2.5-flash',
    needsBaseUrl: false,
    defaultBaseUrl: 'https://generativelanguage.googleapis.com/v1beta',
  ),
  openaiCompatible(
    id: 'openai_compatible',
    label: 'OpenAI-compatible (OpenRouter, Groq, Ollama…)',
    defaultModel: 'gpt-4o-mini',
    needsBaseUrl: true,
    defaultBaseUrl: 'https://api.openai.com/v1',
  );

  const CompanionProvider({
    required this.id,
    required this.label,
    required this.defaultModel,
    required this.needsBaseUrl,
    required this.defaultBaseUrl,
  });

  final String id;
  final String label;
  final String defaultModel;
  final bool needsBaseUrl;
  final String defaultBaseUrl;

  static CompanionProvider fromId(String? id) {
    for (final provider in values) {
      if (provider.id == id) return provider;
    }
    return CompanionProvider.gemini;
  }
}

class CompanionAiConfig {
  const CompanionAiConfig({
    required this.enabled,
    required this.provider,
    required this.model,
    required this.apiKey,
    this.baseUrl = '',
  });

  final bool enabled;
  final CompanionProvider provider;
  final String model;
  final String apiKey;
  final String baseUrl;

  String get effectiveModel =>
      model.trim().isEmpty ? provider.defaultModel : model.trim();

  String get effectiveBaseUrl {
    final trimmed = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return trimmed.isEmpty ? provider.defaultBaseUrl : trimmed;
  }

  /// True when enough settings are filled in to attempt a request.
  /// Local OpenAI-compatible servers (e.g. Ollama) may leave the key empty.
  bool get isConfigured {
    if (provider == CompanionProvider.gemini) {
      return apiKey.trim().isNotEmpty;
    }
    return apiKey.trim().isNotEmpty || effectiveBaseUrl.contains('localhost') || effectiveBaseUrl.contains('127.0.0.1');
  }

  /// Removes any accidental occurrence of the API key from error strings
  /// before displaying or logging them.
  String sanitizeMessage(String message) {
    final key = apiKey.trim();
    if (key.isEmpty) return message;
    return message.replaceAll(key, '[REDACTED]');
  }
}
