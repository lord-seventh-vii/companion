import 'package:material_ui/material_ui.dart';
import 'package:saber/companion/ai_client.dart';
import 'package:saber/companion/ai_settings.dart';
import 'package:saber/companion/tutorial_dialog.dart';
import 'package:saber/components/settings/settings_subtitle.dart';
import 'package:saber/data/prefs.dart';

class CompanionSettingsSection extends StatefulWidget {
  const CompanionSettingsSection({super.key});

  @override
  State<CompanionSettingsSection> createState() =>
      _CompanionSettingsSectionState();
}

class _CompanionSettingsSectionState extends State<CompanionSettingsSection> {
  final _modelController = TextEditingController();
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();

  bool _loaded = false;
  bool _obscureKey = true;
  bool _testing = false;
  String? _testMessage;
  bool _testSucceeded = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    await Future.wait([
      stows.companionEnabled.waitUntilRead(),
      stows.companionProvider.waitUntilRead(),
      stows.companionModel.waitUntilRead(),
      stows.companionBaseUrl.waitUntilRead(),
      stows.companionApiKey.waitUntilRead(),
    ]);
    if (!mounted) return;
    _modelController.text = stows.companionModel.value;
    _baseUrlController.text = stows.companionBaseUrl.value;
    _apiKeyController.text = stows.companionApiKey.value;
    setState(() => _loaded = true);
  }

  @override
  void dispose() {
    _modelController.dispose();
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  CompanionAiConfig _currentConfig() => CompanionAiConfig(
    enabled: stows.companionEnabled.value,
    provider: CompanionProvider.fromId(stows.companionProvider.value),
    model: _modelController.text,
    apiKey: _apiKeyController.text,
    baseUrl: _baseUrlController.text,
  );

  void _saveFields() {
    stows.companionModel.value = _modelController.text.trim();
    stows.companionBaseUrl.value = _baseUrlController.text.trim();
    stows.companionApiKey.value = _apiKeyController.text.trim();
  }

  Future<void> _testConnection() async {
    _saveFields();
    setState(() {
      _testing = true;
      _testMessage = null;
      _testSucceeded = false;
    });

    final client = CompanionAiClient();
    try {
      final reply = await client.testConnection(_currentConfig());
      if (!mounted) return;
      setState(() {
        _testSucceeded = true;
        _testMessage = 'Connected! AI replied: "$reply"';
      });
    } on CompanionAiException catch (e) {
      if (!mounted) return;
      setState(() {
        _testSucceeded = false;
        _testMessage = e.message;
      });
    } finally {
      client.dispose();
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (!_loaded) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsSubtitle(subtitle: 'Companion AI'),
          Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          ),
        ],
      );
    }

    final provider = CompanionProvider.fromId(stows.companionProvider.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SettingsSubtitle(subtitle: 'Companion AI'),
        SwitchListTile(
          title: const Text('Trigger on handwritten "?"'),
          subtitle: const Text(
            'Checks for "?" on your tablet after a 2-second pause',
          ),
          value: stows.companionEnabled.value,
          onChanged: (value) {
            stows.companionEnabled.value = value;
            setState(() {});
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.privacy_tip_outlined, color: colorScheme.primary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Privacy notice: When a "?" is detected, a compressed image '
                    'of the question and nearby page content (including pictures) '
                    'is sent directly to your chosen AI provider. Nothing is sent '
                    'until "?" is detected. Your API key is stored encrypted on '
                    'this device and is never logged, backed up, or synced.',
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: DropdownButtonFormField<CompanionProvider>(
            initialValue: provider,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'AI provider',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final p in CompanionProvider.values)
                DropdownMenuItem(value: p, child: Text(p.label)),
            ],
            onChanged: (selected) {
              if (selected == null) return;
              stows.companionProvider.value = selected.id;
              _modelController.text = selected.defaultModel;
              stows.companionModel.value = selected.defaultModel;
              setState(() {
                _testMessage = null;
              });
            },
          ),
        ),
        if (provider.needsBaseUrl)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: TextField(
              controller: _baseUrlController,
              decoration: InputDecoration(
                labelText: 'Server Base URL',
                hintText: provider.defaultBaseUrl,
                border: const OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              onChanged: (_) => _saveFields(),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: TextField(
            controller: _modelController,
            decoration: InputDecoration(
              labelText: 'Model name',
              hintText: provider.defaultModel,
              border: const OutlineInputBorder(),
            ),
            autocorrect: false,
            onChanged: (_) => _saveFields(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: TextField(
            controller: _apiKeyController,
            obscureText: _obscureKey,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Your API key (stored encrypted)',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _obscureKey ? 'Show key' : 'Hide key',
                icon: Icon(
                  _obscureKey ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
            onChanged: (_) => _saveFields(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: _testing ? null : _testConnection,
                icon: _testing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.wifi_tethering_rounded),
                label: Text(_testing ? 'Testing…' : 'Test connection'),
              ),
              OutlinedButton.icon(
                onPressed: () => CompanionTutorials.show(context),
                icon: const Icon(Icons.menu_book_rounded),
                label: const Text('Show tutorial'),
              ),
            ],
          ),
        ),
        if (_testMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              _testMessage!,
              style: TextStyle(
                color: _testSucceeded ? Colors.green.shade700 : colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}
