import '../core/api_config.dart';

/// The authenticated user returned by the API (Exercise 1 + Exercise 7 profile).
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.token,
    this.phone = '',
    this.address = '',
    this.latitude,
    this.longitude,
    this.avatarPath,
  });

  final int id;
  final String name;
  final String email;
  final String role; // 'client' | 'pharmacist'
  final String token;
  final String phone;
  final String address;
  final double? latitude;
  final double? longitude;
  final String? avatarPath; // relative, e.g. /uploads/avatars/2_ab12.jpg

  bool get isPharmacist => role == 'pharmacist';
  bool get hasLocation => latitude != null && longitude != null;
  String get initial => name.isNotEmpty ? name[0].toUpperCase() : '?';

  /// Full address of the profile picture on the server, or null.
  String? get avatarUrl =>
      avatarPath == null ? null : '$kApiBaseUrl$avatarPath';

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        email: (json['email'] ?? '') as String,
        role: json['role'] as String,
        token: json['token'] as String,
        phone: (json['phone'] ?? '') as String,
        address: (json['address'] ?? '') as String,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        avatarPath: json['avatar_url'] as String?,
      );

  /// Profile routes (/users/me...) return the user WITHOUT a token: keep ours.
  AppUser withProfile(Map<String, dynamic> json) =>
      AppUser.fromJson({...json, 'token': token});
}
