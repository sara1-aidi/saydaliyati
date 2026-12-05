import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'auth_provider.dart';

/// Encrypted on the device: Keychain (iOS/macOS), Android Keystore,
/// libsecret (Linux), DPAPI (Windows), WebCrypto (web).
final secureStorageProvider =
    Provider<FlutterSecureStorage>((_) => const FlutterSecureStorage());

/// The two search bars of the app.
enum SearchKind { products, places }

/// The last searches typed in one search bar, newest first.
/// Kept per signed-in user, so two accounts on one phone do not share them.
class SearchHistoryNotifier
    extends FamilyAsyncNotifier<List<String>, SearchKind> {
  static const maxEntries = 8;

  FlutterSecureStorage get _storage => ref.read(secureStorageProvider);
  late String _key;

  @override
  Future<List<String>> build(SearchKind kind) async {
    final userId = ref.watch(authProvider.select((u) => u?.id));
    _key = 'search_history.${kind.name}.${userId ?? 'guest'}';
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return const [];
      return (jsonDecode(raw) as List).cast<String>();
    } catch (_) {
      return const []; // unreadable or storage unavailable: start empty
    }
  }

  Future<void> add(String term) async {
    final text = term.trim();
    if (text.length < 2) return;
    final old = await future; // wait for the saved list if still loading
    await _save([
      text,
      ...old.where((t) => t.toLowerCase() != text.toLowerCase()),
    ].take(maxEntries).toList());
  }

  Future<void> remove(String term) async {
    await _save([...await future]..remove(term));
  }

  Future<void> clear() async {
    state = const AsyncData([]);
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }

  Future<void> _save(List<String> list) async {
    state = AsyncData(list);
    try {
      await _storage.write(key: _key, value: jsonEncode(list));
    } catch (_) {
      // keep the in-memory list even if the device storage refused
    }
  }
}

final searchHistoryProvider = AsyncNotifierProvider.family<
    SearchHistoryNotifier, List<String>, SearchKind>(SearchHistoryNotifier.new);
