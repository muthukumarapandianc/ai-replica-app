import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/app_settings_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final ctl = ref.read(appSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Theme section
          ListTile(
            title: const Text('Theme'),
            subtitle: Text(settings.theme.label),
          ),
          const SizedBox(height: 8),
          RadioListTile<ThemeChoice>(
            title: const Text('System (Auto)'),
            value: ThemeChoice.system,
            groupValue: settings.theme,
            onChanged: (choice) async {
              if (choice != null) await ctl.setTheme(choice);
            },
          ),
          RadioListTile<ThemeChoice>(
            title: const Text('Light'),
            value: ThemeChoice.light,
            groupValue: settings.theme,
            onChanged: (choice) async {
              if (choice != null) await ctl.setTheme(choice);
            },
          ),
          RadioListTile<ThemeChoice>(
            title: const Text('Dark'),
            value: ThemeChoice.dark,
            groupValue: settings.theme,
            onChanged: (choice) async {
              if (choice != null) await ctl.setTheme(choice);
            },
          ),

          const Divider(height: 32),

          // RAG Top-K
          ListTile(
            title: const Text('Chat context (Top-K)'),
            subtitle: Text(
              'How many Firebase rows/chunks to retrieve (currently ${settings.ragTopK}).',
            ),
          ),
          Slider(
            value: settings.ragTopK.toDouble().clamp(1, 50),
            min: 1,
            max: 50,
            divisions: 49,
            label: settings.ragTopK.toString(),
            onChanged: (v) => ctl.setTopK(v.round()),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Tip: Higher values give broader context but can be slower.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
