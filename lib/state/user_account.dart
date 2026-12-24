import 'package:material_ui/material_ui.dart';

/// Supported authentication providers for Baigorpor.
enum AuthProviderType {
  guest('Guest (Local-First)'),
  email('อีเมล'),
  google('Google'),
  apple('Apple ID');

  const AuthProviderType(this.label);
  final String label;
}

/// Persisted user account profile.
class UserAccount {
  const UserAccount({
    required this.id,
    required this.displayName,
    required this.email,
    required this.provider,
    required this.createdAt,
  });

  final String id;
  final String displayName;
  final String email;
  final AuthProviderType provider;
  final DateTime createdAt;

  bool get isGuest => provider == AuthProviderType.guest;

  String get initials {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return 'กพ';
    return trimmed.characters.take(2).toString().toUpperCase();
  }

  UserAccount copyWith({
    String? displayName,
    String? email,
    AuthProviderType? provider,
  }) =>
      UserAccount(
        id: id,
        displayName: displayName ?? this.displayName,
        email: email ?? this.email,
        provider: provider ?? this.provider,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'email': email,
        'provider': provider.name,
        'createdAt': createdAt.toIso8601String(),
      };

  static UserAccount? fromJson(Map<String, dynamic>? json) {
    if (json == null || json['id'] == null) return null;
    final pName = json['provider'] as String? ?? 'guest';
    final provider = AuthProviderType.values.firstWhere(
      (e) => e.name == pName,
      orElse: () => AuthProviderType.guest,
    );
    return UserAccount(
      id: json['id'] as String,
      displayName: (json['displayName'] as String?) ?? 'ผู้เตรียมสอบ ก.พ.',
      email: (json['email'] as String?) ?? '',
      provider: provider,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
