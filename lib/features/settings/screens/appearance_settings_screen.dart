import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/providers/theme_provider.dart';

class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  // Preset accent colors
  static const List<Color> presetColors = [
    Color(0xFF1D9E75), // M-Pesa green (default)

    // Vibrant / energetic
    Color(0xFF6366F1), // Indigo
    Color(0xFF8B5CF6), // Violet
    Color(0xFFEC4899), // Pink / Magenta
    Color(0xFFF59E0B), // Amber

    // Cool / professional
    Color(0xFF0EA5E9), // Sky blue
    Color(0xFF06B6D4), // Cyan
    Color(0xFF3B82F6), // Blue
    Color(0xFF14B8A6), // Teal

    // Deep / premium
    Color(0xFF7C3AED), // Deep purple
    Color(0xFFDB2777), // Rose
    Color(0xFF0F766E), // Dark teal
    Color(0xFF1E40AF), // Deep blue

    // Neutral-adjacent
    Color(0xFF475569), // Slate
    Color(0xFF57534E), // Warm stone / charcoal
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeSettings = ref.watch(themeSettingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appearance'),
      ),
      body: ListView(
        children: [
          // Theme Mode Section
          _buildSectionHeader(context, 'Theme Mode'),
          RadioListTile<ThemeMode>(
            title: const Text('Light'),
            subtitle: const Text('Always use light theme'),
            value: ThemeMode.light,
            groupValue: themeSettings.themeMode,
            onChanged: (mode) {
              if (mode != null) {
                ref.read(themeSettingsProvider.notifier).setThemeMode(mode);
              }
            },
          ),
          RadioListTile<ThemeMode>(
            title: const Text('Dark'),
            subtitle: const Text('Always use dark theme (AMOLED black)'),
            value: ThemeMode.dark,
            groupValue: themeSettings.themeMode,
            onChanged: (mode) {
              if (mode != null) {
                ref.read(themeSettingsProvider.notifier).setThemeMode(mode);
              }
            },
          ),
          RadioListTile<ThemeMode>(
            title: const Text('System'),
            subtitle: const Text('Follow system settings'),
            value: ThemeMode.system,
            groupValue: themeSettings.themeMode,
            onChanged: (mode) {
              if (mode != null) {
                ref.read(themeSettingsProvider.notifier).setThemeMode(mode);
              }
            },
          ),

          const Divider(),

          // Accent Color Section
          _buildSectionHeader(context, 'Accent Color'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: presetColors.map((color) {
                final isSelected = color.toARGB32() == themeSettings.accentColor.toARGB32();
                return GestureDetector(
                  onTap: () {
                    ref.read(themeSettingsProvider.notifier).setAccentColor(color);
                  },
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: isSelected
                          ? Border.all(
                              color: theme.colorScheme.onSurface,
                              width: 3,
                            )
                          : null,
                    ),
                    child: isSelected
                        ? Icon(
                            Icons.check,
                            color: _getContrastColor(color),
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 16),

          // Preview Section
          _buildSectionHeader(context, 'Preview'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    FilledButton(
                      onPressed: () {},
                      child: const Text('Primary Button'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {},
                      child: const Text('Outlined Button'),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: 0.7,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Color _getContrastColor(Color background) {
    // Simple luminance-based contrast
    final luminance = (0.299 * background.red +
            0.587 * background.green +
            0.114 * background.blue) /
        255;
    return luminance > 0.5 ? Colors.black : Colors.white;
  }
}
