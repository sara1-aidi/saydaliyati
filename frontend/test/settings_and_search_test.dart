import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saydaliyati/l10n/app_strings.dart';
import 'package:saydaliyati/main.dart';
import 'package:saydaliyati/models/app_user.dart';
import 'package:saydaliyati/providers/auth_provider.dart';
import 'package:saydaliyati/screens/client/profile_tab.dart';
import 'package:saydaliyati/providers/search_history_provider.dart';
import 'package:saydaliyati/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> containerWith(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('shared_preferences settings', () {
    test('defaults: system theme, device language', () async {
      final c = await containerWith({});
      expect(c.read(themeModeProvider), ThemeMode.system);
      expect(c.read(localeProvider), isNull);
    });

    test('choices are saved and read back on the next start', () async {
      final c = await containerWith({});
      await c.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await c.read(localeProvider.notifier).set(const Locale('fr'));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'dark');
      expect(prefs.getString('language_code'), 'fr');

      final restarted = await containerWith({
        'theme_mode': prefs.getString('theme_mode')!,
        'language_code': prefs.getString('language_code')!,
      });
      expect(restarted.read(themeModeProvider), ThemeMode.dark);
      expect(restarted.read(localeProvider), const Locale('fr'));

      await restarted.read(localeProvider.notifier).set(null);
      final latest = await SharedPreferences.getInstance();
      expect(latest.getString('language_code'), isNull);
    });
  });

  group('secure_storage search history', () {
    test('newest first, no duplicates, at most 8, persisted', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final c = await containerWith({});
      final history = c.read(searchHistoryProvider(SearchKind.products).notifier);
      await c.read(searchHistoryProvider(SearchKind.products).future);

      await history.add('doliprane');
      await history.add('  x '); // too short: ignored
      await history.add('Vitamin C');
      await history.add('DOLIPRANE'); // same term, moves to the top
      expect(c.read(searchHistoryProvider(SearchKind.products)).value,
          ['DOLIPRANE', 'Vitamin C']);

      for (var i = 0; i < 10; i++) {
        await history.add('term $i');
      }
      final list = c.read(searchHistoryProvider(SearchKind.products)).value!;
      expect(list.length, 8);
      expect(list.first, 'term 9');

      // Stored encrypted under a per-bar, per-user key; the places bar is separate.
      final stored = await const FlutterSecureStorage()
          .read(key: 'search_history.products.guest');
      expect(stored, contains('term 9'));
      expect(await c.read(searchHistoryProvider(SearchKind.places).future), isEmpty);

      // A fresh start reads it back.
      final restarted = await containerWith({});
      expect(
          await restarted.read(searchHistoryProvider(SearchKind.products).future),
          list);

      await history.remove('term 9');
      expect(c.read(searchHistoryProvider(SearchKind.products)).value!.first,
          'term 8');
      await history.clear();
      expect(c.read(searchHistoryProvider(SearchKind.products)).value, isEmpty);
      expect(await const FlutterSecureStorage()
          .read(key: 'search_history.products.guest'), isNull);
    });
  });

  testWidgets('saved dark mode + Arabic are applied at start-up', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'theme_mode': 'dark', 'language_code': 'ar'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const SaydaliyatiApp(),
    ));
    await tester.pumpAndSettle();

    final context = tester.element(find.text('Welcome back')); // login screen
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Directionality.of(context), TextDirection.rtl);
    expect(AppStrings.of(context).navStore, 'المتجر');
  });

  flowTest();
}

class _SignedInClient extends AuthNotifier {
  @override
  AppUser? build() => const AppUser(
      id: 2, name: 'Amine Boudiaf', email: 'amine@example.dz',
      role: 'client', token: 'test-token');
}

void flowTest() {
  testWidgets('store search history + theme and language from the profile',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'theme_mode': 'light'});
    FlutterSecureStorage.setMockInitialValues(
        {'search_history.products.2': '["doliprane"]'});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(_SignedInClient.new),
      ],
      child: const SaydaliyatiApp(),
    ));
    await tester.pumpAndSettle();

    // Store: focusing the empty search bar shows the saved searches.
    final search = find.byType(TextField).first;
    expect(find.text('Recent searches'), findsNothing);
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsOneWidget);
    await tester.tap(find.widgetWithText(InputChip, 'doliprane'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'doliprane'), findsOneWidget);

    // Typing + search key saves the new term first.
    await tester.enterText(search, 'vitamin');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(
        await const FlutterSecureStorage()
            .read(key: 'search_history.products.2'),
        '["vitamin","doliprane"]');

    // Profile: dark mode, saved in shared_preferences.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sign out'), 200,
        scrollable: find
            .descendant(
                of: find.byType(ProfileTab), matching: find.byType(Scrollable))
            .first);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.text('Dark'))).brightness,
        Brightness.dark);
    expect(prefs.getString('theme_mode'), 'dark');

    // Language: French, saved in shared_preferences.
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(find.text('Profil'), findsOneWidget); // navigation bar label
    expect(find.text('Sombre'), findsOneWidget);
    expect(prefs.getString('language_code'), 'fr');

    // Every tab still builds in dark mode + French.
    for (final tab in ['Boutique', 'Panier', 'Commandes', 'Profil']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
  });
}
