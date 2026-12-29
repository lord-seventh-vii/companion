import 'package:material_ui/material_ui.dart';
import 'package:saber/data/prefs.dart';

class CompanionTutorialCard {
  const CompanionTutorialCard({
    required this.version,
    required this.icon,
    required this.title,
    required this.body,
  });

  final int version;
  final IconData icon;
  final String title;
  final String body;
}

/// Versioned short tutorials for Companion features.
///
/// Whenever a new feature is shipped, bump [currentVersion] and append a short
/// plain-language [CompanionTutorialCard] so users automatically see it once
/// and can reopen it anytime from Settings.
class CompanionTutorials {
  const CompanionTutorials._();

  static const int currentVersion = 1;

  static const List<CompanionTutorialCard> cards = [
    CompanionTutorialCard(
      version: 1,
      icon: Icons.help_outline_rounded,
      title: 'Ask with a handwritten "?"',
      body:
          'Write a question (or import a photo or PDF) in English, Hindi, or '
          'Hinglish. Draw a "?" (hook + dot) at the end and pause for 2 seconds. '
          'If you keep writing, Companion waits.',
    ),
    CompanionTutorialCard(
      version: 1,
      icon: Icons.key_rounded,
      title: 'Set up your Gemini API key',
      body:
          'Open Settings → Companion AI, paste your own Gemini API key, and tap '
          '"Test connection". Your key is stored encrypted on this tablet and is '
          'never logged, backed up, or synced.',
    ),
    CompanionTutorialCard(
      version: 1,
      icon: Icons.privacy_tip_outlined,
      title: 'How your page is sent',
      body:
          'Question mark detection happens on your tablet. Nothing is sent '
          'until a "?" is detected — then a compressed image of that area '
          'goes directly to your chosen AI provider.',
    ),
    CompanionTutorialCard(
      version: 1,
      icon: Icons.undo_rounded,
      title: 'Weak network, remove & undo',
      body:
          'A small "Thinking…" badge appears while waiting so you can keep '
          'writing smoothly. If a request fails, your ink stays safe and you '
          'can tap Retry. Tap "×" on any reply to remove it, or use Undo.',
    ),
  ];

  static Future<void> showIfUnseen(BuildContext context) async {
    await stows.companionSeenTutorialVersion.waitUntilRead();
    if (!context.mounted) return;
    if (stows.companionSeenTutorialVersion.value >= currentVersion) return;
    await show(context);
  }

  static Future<void> show(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome_rounded),
            SizedBox(width: 8),
            Expanded(child: Text('Companion Quick Guide')),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final card in cards)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          card.icon,
                          color: Theme.of(dialogContext).colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                card.title,
                                style: Theme.of(
                                  dialogContext,
                                ).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                card.body,
                                style: Theme.of(
                                  dialogContext,
                                ).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
    stows.companionSeenTutorialVersion.value = currentVersion;
  }
}
