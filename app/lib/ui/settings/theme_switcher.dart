import 'package:flutter/material.dart';

/// A three-way theme control: Light / Dark / Auto (follows OS).
///
/// Writes to the [profiles] table (and therefore outbox) so the choice is
/// synced across devices via LWW. The local [ThemeMode] is applied
/// immediately for responsive UI.
class ThemeSwitcher extends StatelessWidget {
  const ThemeSwitcher({
    super.key,
    required this.themeMode,
    required this.onChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = <(String, ThemeMode)>[
      ('System', ThemeMode.system),
      ('Light', ThemeMode.light),
      ('Dark', ThemeMode.dark),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Theme', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          SegmentedButton<ThemeMode>(
            segments: [
              for (final (label, mode) in options)
                ButtonSegment<ThemeMode>(
                  value: mode,
                  label: Text(label),
                  icon: Icon(_iconFor(mode)),
                ),
            ],
            selected: {themeMode},
            onSelectionChanged: (selection) {
              final mode = selection.first;
              if (mode != themeMode) onChanged(mode);
            },
          ),
        ],
      ),
    );
  }

  IconData _iconFor(ThemeMode mode) => switch (mode) {
        ThemeMode.system => Icons.brightness_auto,
        ThemeMode.light => Icons.light_mode,
        ThemeMode.dark => Icons.dark_mode,
      };
}
