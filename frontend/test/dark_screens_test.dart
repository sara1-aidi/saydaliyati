import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saydaliyati/core/app_theme.dart';
import 'package:saydaliyati/data/mock_products.dart';
import 'package:saydaliyati/models/app_user.dart';
import 'package:saydaliyati/providers/auth_provider.dart';
import 'package:saydaliyati/screens/auth/register_screen.dart';
import 'package:saydaliyati/screens/client/product_details_screen.dart';
import 'package:saydaliyati/screens/pharmacist/pharmacist_dashboard_screen.dart';
import 'package:saydaliyati/screens/pharmacist/product_form_screen.dart';
import 'package:saydaliyati/screens/profile/address_picker_screen.dart';
import 'package:saydaliyati/screens/profile/change_password_screen.dart';
import 'package:saydaliyati/screens/profile/edit_profile_screen.dart';

class _Pharmacist extends AuthNotifier {
  @override
  AppUser? build() => const AppUser(
      id: 1, name: 'Dr. Samira Benali', email: 'pharmacist@saydaliyati.dz',
      role: 'pharmacist', token: 't');
}

/// Every screen outside the client tabs builds in dark mode without errors.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final screens = <String, Widget Function()>{
    'product details': () => ProductDetailsScreen(product: mockProducts.first),
    'pharmacist dashboard': () => const PharmacistDashboardScreen(),
    'product form': () => ProductFormScreen(product: mockProducts[1]),
    'register': () => const RegisterScreen(),
    'edit profile': () => const EditProfileScreen(),
    'change password': () => const ChangePasswordScreen(),
    'address picker': () => const AddressPickerScreen(),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key} in dark mode', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [authProvider.overrideWith(_Pharmacist.new)],
        child: MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: ThemeMode.dark,
          home: entry.value(),
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      final scaffold = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(scaffold).brightness, Brightness.dark);
      expect(scaffold.colors.surface, AppPalette.dark.surface);
    });
  }
}
