import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User profile model
class UserProfile {
  final String name;
  final String? avatarPath; // null = use default, path = custom image
  final int? presetAvatarIndex; // 0-5 for preset avatars

  const UserProfile({
    this.name = 'User',
    this.avatarPath,
    this.presetAvatarIndex,
  });

  UserProfile copyWith({
    String? name,
    String? avatarPath,
    int? presetAvatarIndex,
    bool clearAvatar = false,
    bool clearPreset = false,
  }) {
    return UserProfile(
      name: name ?? this.name,
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
      presetAvatarIndex:
          clearPreset ? null : (presetAvatarIndex ?? this.presetAvatarIndex),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'avatarPath': avatarPath,
        'presetAvatarIndex': presetAvatarIndex,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: json['name'] as String? ?? 'User',
      avatarPath: json['avatarPath'] as String?,
      presetAvatarIndex: json['presetAvatarIndex'] as int?,
    );
  }
}

/// Provider for user profile state
class UserProfileNotifier extends StateNotifier<UserProfile> {
  UserProfileNotifier() : super(const UserProfile()) {
    _loadProfile();
  }

  static const _keyName = 'user_profile_name';
  static const _keyAvatarPath = 'user_profile_avatar_path';
  static const _keyPresetAvatar = 'user_profile_preset_avatar';

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    state = UserProfile(
      name: prefs.getString(_keyName) ?? 'User',
      avatarPath: prefs.getString(_keyAvatarPath),
      presetAvatarIndex: prefs.getInt(_keyPresetAvatar),
    );
  }

  Future<void> updateProfile({
    String? name,
    String? avatarPath,
    int? presetAvatarIndex,
    bool clearAvatar = false,
    bool clearPreset = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    if (name != null) {
      await prefs.setString(_keyName, name);
    }

    if (clearAvatar) {
      await prefs.remove(_keyAvatarPath);
    } else if (avatarPath != null) {
      await prefs.setString(_keyAvatarPath, avatarPath);
    }

    if (clearPreset) {
      await prefs.remove(_keyPresetAvatar);
    } else if (presetAvatarIndex != null) {
      await prefs.setInt(_keyPresetAvatar, presetAvatarIndex);
    }

    state = state.copyWith(
      name: name,
      avatarPath: avatarPath,
      presetAvatarIndex: presetAvatarIndex,
      clearAvatar: clearAvatar,
      clearPreset: clearPreset,
    );
  }

  Future<void> resetProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyName);
    await prefs.remove(_keyAvatarPath);
    await prefs.remove(_keyPresetAvatar);
    state = const UserProfile();
  }
}

final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfile>((ref) {
  return UserProfileNotifier();
});
