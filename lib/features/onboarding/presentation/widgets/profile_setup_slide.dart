import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smartpesa/features/settings/providers/user_profile_provider.dart';

/// Onboarding slide for setting up user profile (name + avatar)
class ProfileSetupSlide extends ConsumerStatefulWidget {
  const ProfileSetupSlide({super.key});

  @override
  ConsumerState<ProfileSetupSlide> createState() => ProfileSetupSlideState();
}

class ProfileSetupSlideState extends ConsumerState<ProfileSetupSlide> {
  late TextEditingController _nameController;
  String? _tempAvatarPath;
  int? _tempPresetIndex;

  static const _mpesaGreen = Color(0xFF1D9E75);

  // 6 preset avatars
  static const List<String> _presetAvatars = [
    'assets/images/avatars/avatar_1.png',
    'assets/images/avatars/avatar_2.png',
    'assets/images/avatars/avatar_3.png',
    'assets/images/avatars/avatar_4.png',
    'assets/images/avatars/avatar_5.png',
    'assets/images/avatars/avatar_6.png',
  ];

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider);
    _nameController = TextEditingController(text: profile.name);
    _tempAvatarPath = profile.avatarPath;
    _tempPresetIndex = profile.presetAvatarIndex;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get isValid => _nameController.text.trim().isNotEmpty;

  Future<void> saveProfile() async {
    if (!isValid) return;

    await ref.read(userProfileProvider.notifier).updateProfile(
          name: _nameController.text.trim(),
          avatarPath: _tempAvatarPath,
          presetAvatarIndex: _tempPresetIndex,
          clearAvatar: _tempAvatarPath == null,
          clearPreset: _tempPresetIndex == null,
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 20),

            // Title
            Text(
              'Set Up Your Profile',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Add your name and choose an avatar to personalize your experience',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),

            // Avatar Preview
            _buildAvatarPreview(theme),
            const SizedBox(height: 24),

            // Avatar Grid
            _buildAvatarGrid(theme),
            const SizedBox(height: 16),

            // Upload custom photo button
            OutlinedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.photo_camera_rounded),
              label: const Text('Upload Photo'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Name field
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Your Name',
                hintText: 'Enter your name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.person_outline_rounded),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarPreview(ThemeData theme) {
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: _mpesaGreen.withValues(alpha: 0.3),
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: _mpesaGreen.withValues(alpha: 0.2),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: ClipOval(
        child: _buildAvatarImage(theme),
      ),
    );
  }

  Widget _buildAvatarImage(ThemeData theme) {
    // Custom photo from gallery
    if (_tempAvatarPath != null) {
      return Image.file(
        File(_tempAvatarPath!),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallbackAvatar(theme),
      );
    }

    // Preset avatar
    if (_tempPresetIndex != null &&
        _tempPresetIndex! >= 0 &&
        _tempPresetIndex! < _presetAvatars.length) {
      return Image.asset(
        _presetAvatars[_tempPresetIndex!],
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallbackAvatar(theme),
      );
    }

    // Default fallback
    return _buildFallbackAvatar(theme);
  }

  Widget _buildFallbackAvatar(ThemeData theme) {
    return Container(
      color: _mpesaGreen.withValues(alpha: 0.15),
      child: Icon(
        Icons.person_rounded,
        size: 48,
        color: _mpesaGreen,
      ),
    );
  }

  Widget _buildAvatarGrid(ThemeData theme) {
    return SizedBox(
      height: 200,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: _presetAvatars.length,
        itemBuilder: (context, index) {
          final isSelected = _tempPresetIndex == index;
          return GestureDetector(
            onTap: () {
              setState(() {
                _tempPresetIndex = index;
                _tempAvatarPath = null; // Clear custom photo
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? _mpesaGreen
                      : theme.colorScheme.outline.withValues(alpha: 0.2),
                  width: isSelected ? 3 : 1.5,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: _mpesaGreen.withValues(alpha: 0.3),
                          blurRadius: 12,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: ClipOval(
                child: Image.asset(
                  _presetAvatars[index],
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.person_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );

    if (image != null && mounted) {
      setState(() {
        _tempAvatarPath = image.path;
        _tempPresetIndex = null; // Clear preset selection
      });
    }
  }
}
