import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../models/app_user.dart';
import 'cart_provider.dart';
import 'ui_providers.dart';
import 'orders_provider.dart';

class AuthNotifier extends Notifier<AppUser?> {
  @override
  AppUser? build() => null;

  ApiClient get _api => ref.read(apiClientProvider);

  Future<void> login(String email, String password) async {
    final data = await _api.post('/auth/login',
        auth: false, body: {'email': email, 'password': password});
    state = AppUser.fromJson(data as Map<String, dynamic>);
  }

  /// Creates a CLIENT account and signs the user in straight away.
  Future<void> register(String name, String email, String password) async {
    final data = await _api.post('/auth/register',
        auth: false,
        body: {'name': name, 'email': email, 'password': password});
    state = AppUser.fromJson(data as Map<String, dynamic>);
  }

  // ------------------------------------------------ profile (Exercise 7)
  Future<void> updateProfile({
    required String name,
    required String email,
    required String phone,
  }) async {
    final data = await _api
        .put('/users/me', body: {'name': name, 'email': email, 'phone': phone});
    _applyProfile(data);
  }

  /// The server keeps THIS session and signs out the user's other devices.
  Future<void> changePassword(String currentPassword, String newPassword) =>
      _api.put('/users/me/password', body: {
        'current_password': currentPassword,
        'new_password': newPassword,
      });

  Future<void> updateAddress(
      String address, double latitude, double longitude) async {
    final data = await _api.put('/users/me/address', body: {
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
    });
    _applyProfile(data);
  }

  Future<void> uploadAvatar(Uint8List bytes, String filename) async {
    _applyProfile(await _api.upload('/users/me/avatar', bytes, filename));
  }

  Future<void> removeAvatar() async {
    _applyProfile(await _api.delete('/users/me/avatar'));
  }

  void _applyProfile(dynamic data) {
    final current = state;
    if (current == null) return; // signed out while the request was running
    state = current.withProfile(data as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await _api.post('/auth/logout'); // delete the session on the server
    } catch (_) {
      // even if the server is unreachable, sign out locally
    }
    _clearLocalState();
  }

  /// Called by ApiClient when the server says the token is no longer valid.
  void sessionExpired() => _clearLocalState();

  void _clearLocalState() {
    state = null;

    ref.invalidate(cartProvider);
    ref.invalidate(clientTabProvider);
    ref.invalidate(ordersProvider);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AppUser?>(AuthNotifier.new);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    tokenReader: () => ref.read(authProvider)?.token,
    onUnauthorized: () => ref.read(authProvider.notifier).sessionExpired(),
  ),
);
