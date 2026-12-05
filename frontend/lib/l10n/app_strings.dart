import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Translated texts (Exercise: language selection).
///
/// Only part of the app is translated: the navigation bar, the store header
/// and search, and the profile page. Everything else stays in English.
/// Each language is a class, so a missing translation is a compile error.
///
/// Use: `context.l10n.navStore`.
abstract class AppStrings {
  static const supportedLocales = [Locale('en'), Locale('fr'), Locale('ar')];

  /// Language names, written in their own language (for the picker).
  static const languageNames = {'en': 'English', 'fr': 'Français', 'ar': 'العربية'};

  static const delegate = _AppStringsDelegate();

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ?? const _En();

  static AppStrings forLocale(Locale locale) => switch (locale.languageCode) {
        'fr' => const _Fr(),
        'ar' => const _Ar(),
        _ => const _En(),
      };

  // navigation
  String get navStore;
  String get navCart;
  String get navOrders;
  String get navProfile;

  // store
  String get hello;
  String helloName(String name);
  String get homeQuestion;
  String get searchHint;
  String get popularProducts;
  String get results;
  String itemCount(int n);
  String get recentSearches;
  String get clearHistory;

  // profile
  String get sectionAccount;
  String get personalInfo;
  String get personalInfoHint;
  String get deliveryAddress;
  String get addressNotSet;
  String get changePassword;
  String get changePasswordHint;
  String get signOut;
  String get removePhoto;
  String get photoUpdated;
  String get photoRemoved;
  String get profileUpdated;
  String get addressSaved;
  String get passwordChanged;

  // preferences
  String get sectionPreferences;
  String get language;
  String get systemDefault;
  String get theme;
  String get themeSystem;
  String get themeLight;
  String get themeDark;

  // address picker
  String get searchPlaceHint;
}

class _En implements AppStrings {
  const _En();
  @override String get navStore => 'Store';
  @override String get navCart => 'Cart';
  @override String get navOrders => 'Orders';
  @override String get navProfile => 'Profile';
  @override String get hello => 'Hello';
  @override String helloName(String name) => 'Hello, $name';
  @override String get homeQuestion => 'What do you need today?';
  @override String get searchHint => 'Search a medicine or a brand';
  @override String get popularProducts => 'Popular products';
  @override String get results => 'Results';
  @override String itemCount(int n) => '$n ${n == 1 ? 'item' : 'items'}';
  @override String get recentSearches => 'Recent searches';
  @override String get clearHistory => 'Clear';
  @override String get sectionAccount => 'Account';
  @override String get personalInfo => 'Personal information';
  @override String get personalInfoHint => 'Name, email, phone';
  @override String get deliveryAddress => 'Delivery address';
  @override String get addressNotSet => 'Not set: choose it on the map';
  @override String get changePassword => 'Change password';
  @override String get changePasswordHint => 'Update your sign-in password';
  @override String get signOut => 'Sign out';
  @override String get removePhoto => 'Remove photo';
  @override String get photoUpdated => 'Profile photo updated';
  @override String get photoRemoved => 'Photo removed';
  @override String get profileUpdated => 'Profile updated';
  @override String get addressSaved => 'Address saved';
  @override String get passwordChanged => 'Password changed';
  @override String get sectionPreferences => 'Preferences';
  @override String get language => 'Language';
  @override String get systemDefault => 'Device language';
  @override String get theme => 'Theme';
  @override String get themeSystem => 'System';
  @override String get themeLight => 'Light';
  @override String get themeDark => 'Dark';
  @override String get searchPlaceHint => 'Search a street, district, city…';
}

class _Fr implements AppStrings {
  const _Fr();
  @override String get navStore => 'Boutique';
  @override String get navCart => 'Panier';
  @override String get navOrders => 'Commandes';
  @override String get navProfile => 'Profil';
  @override String get hello => 'Bonjour';
  @override String helloName(String name) => 'Bonjour, $name';
  @override String get homeQuestion => 'De quoi avez-vous besoin ?';
  @override String get searchHint => 'Rechercher un médicament ou une marque';
  @override String get popularProducts => 'Produits populaires';
  @override String get results => 'Résultats';
  @override String itemCount(int n) => '$n ${n <= 1 ? 'article' : 'articles'}';
  @override String get recentSearches => 'Recherches récentes';
  @override String get clearHistory => 'Effacer';
  @override String get sectionAccount => 'Compte';
  @override String get personalInfo => 'Informations personnelles';
  @override String get personalInfoHint => 'Nom, e-mail, téléphone';
  @override String get deliveryAddress => 'Adresse de livraison';
  @override String get addressNotSet => 'Non définie : choisissez-la sur la carte';
  @override String get changePassword => 'Changer le mot de passe';
  @override String get changePasswordHint => 'Modifier votre mot de passe';
  @override String get signOut => 'Se déconnecter';
  @override String get removePhoto => 'Supprimer la photo';
  @override String get photoUpdated => 'Photo de profil mise à jour';
  @override String get photoRemoved => 'Photo supprimée';
  @override String get profileUpdated => 'Profil mis à jour';
  @override String get addressSaved => 'Adresse enregistrée';
  @override String get passwordChanged => 'Mot de passe modifié';
  @override String get sectionPreferences => 'Préférences';
  @override String get language => 'Langue';
  @override String get systemDefault => "Langue de l'appareil";
  @override String get theme => 'Thème';
  @override String get themeSystem => 'Système';
  @override String get themeLight => 'Clair';
  @override String get themeDark => 'Sombre';
  @override String get searchPlaceHint => 'Rechercher une rue, un quartier, une ville…';
}

class _Ar implements AppStrings {
  const _Ar();
  @override String get navStore => 'المتجر';
  @override String get navCart => 'السلة';
  @override String get navOrders => 'الطلبات';
  @override String get navProfile => 'حسابي';
  @override String get hello => 'مرحبًا';
  @override String helloName(String name) => 'مرحبًا، $name';
  @override String get homeQuestion => 'ماذا تحتاج اليوم؟';
  @override String get searchHint => 'ابحث عن دواء أو علامة تجارية';
  @override String get popularProducts => 'المنتجات الأكثر طلبًا';
  @override String get results => 'النتائج';
  @override String itemCount(int n) => n == 1 ? 'منتج واحد' : '$n منتجات';
  @override String get recentSearches => 'عمليات البحث الأخيرة';
  @override String get clearHistory => 'مسح';
  @override String get sectionAccount => 'الحساب';
  @override String get personalInfo => 'المعلومات الشخصية';
  @override String get personalInfoHint => 'الاسم، البريد الإلكتروني، الهاتف';
  @override String get deliveryAddress => 'عنوان التوصيل';
  @override String get addressNotSet => 'غير محدد: اختره على الخريطة';
  @override String get changePassword => 'تغيير كلمة المرور';
  @override String get changePasswordHint => 'تحديث كلمة مرور الدخول';
  @override String get signOut => 'تسجيل الخروج';
  @override String get removePhoto => 'حذف الصورة';
  @override String get photoUpdated => 'تم تحديث صورة الحساب';
  @override String get photoRemoved => 'تم حذف الصورة';
  @override String get profileUpdated => 'تم تحديث الحساب';
  @override String get addressSaved => 'تم حفظ العنوان';
  @override String get passwordChanged => 'تم تغيير كلمة المرور';
  @override String get sectionPreferences => 'التفضيلات';
  @override String get language => 'اللغة';
  @override String get systemDefault => 'لغة الجهاز';
  @override String get theme => 'المظهر';
  @override String get themeSystem => 'النظام';
  @override String get themeLight => 'فاتح';
  @override String get themeDark => 'داكن';
  @override String get searchPlaceHint => 'ابحث عن شارع، حي، مدينة…';
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppStrings.languageNames.containsKey(locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) =>
      SynchronousFuture(AppStrings.forLocale(locale));

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}

extension AppStringsX on BuildContext {
  AppStrings get l10n => AppStrings.of(this);
}
