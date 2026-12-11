import 'package:core/utils/app_logger.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/main/localizations/language_code_constants.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:tmail_ui_user/main/utils/app_config.dart';

typedef OnServerLanguageApplied = Function(Locale locale);

class LocalizationService extends Translations {

  static const defaultLocale = Locale(LanguageCodeConstants.english, 'US');
  static const fallbackLocale = Locale(LanguageCodeConstants.english, 'US');
  static const brazilianPortugueseLocale = Locale(
    LanguageCodeConstants.portuguese,
    'BR',
  );

  static final supportedLanguageCodes = [
    LanguageCodeConstants.french,
    LanguageCodeConstants.english,
    LanguageCodeConstants.vietnamese,
    LanguageCodeConstants.russian,
    LanguageCodeConstants.arabic,
    LanguageCodeConstants.italian,
    LanguageCodeConstants.german,
    LanguageCodeConstants.mongolian,
    LanguageCodeConstants.portuguese,
    LanguageCodeConstants.japanese,
  ];

  static const List<Locale> supportedLocales = [
    Locale(LanguageCodeConstants.french, 'FR'),
    Locale(LanguageCodeConstants.english, 'US'),
    Locale(LanguageCodeConstants.vietnamese, 'VN'),
    Locale(LanguageCodeConstants.russian, 'RU'),
    Locale(LanguageCodeConstants.arabic, 'TN'),
    Locale(LanguageCodeConstants.italian, 'IT'),
    Locale(LanguageCodeConstants.german, 'DE'),
    Locale(LanguageCodeConstants.mongolian, 'MN'),
    Locale(LanguageCodeConstants.portuguese, 'BR'),
    Locale(LanguageCodeConstants.japanese, 'JP'),
  ];

  /// Locales the user may pick or get: `ALLOWED_LANGUAGES` in its order, or
  /// every supported locale when the option is unset or matches nothing.
  static List<Locale> get availableLocales {
    final allowedLocales = AppConfig.allowedLanguageCodes
        .map(_findSupportedLocale)
        .nonNulls
        .toSet()
        .toList();
    return allowedLocales.isEmpty ? supportedLocales : allowedLocales;
  }

  static Locale get availableDefaultLocale {
    final locales = availableLocales;
    return _containsLanguage(locales, defaultLocale.languageCode)
        ? defaultLocale
        : locales.first;
  }

  static void changeLocale(Locale newLocale) {
    final normalizedLocale = _normalizeLocale(newLocale);
    // Get.updateLocale reassembles the whole app and locks input events until that frame ends.
    if (normalizedLocale == Get.locale) return;
    log('LocalizationService::changeLocale(): New locale is $normalizedLocale');
    Get.updateLocale(normalizedLocale);
  }

  // Tracks catalog state, not permanent: only pt_BR ships a full catalog
  // (bare pt and pt_AO/pt_MZ would land on the partial intl_pt.arb, pt_PT
  // has none), so every Portuguese variant resolves to pt_BR. Drop the
  // pt case here when a dedicated catalog for it lands.
  static Locale _normalizeLocale(Locale locale) {
    if (locale.languageCode == LanguageCodeConstants.portuguese) {
      return brazilianPortugueseLocale;
    }
    return locale;
  }

  static Locale getInitialLocale() {
    try {
      final cachedLocale = _getCachedLocale();
      if (cachedLocale != null && _isAvailableLocale(cachedLocale)) {
        return _normalizeLocale(cachedLocale);
      }

      final deviceLocale = _getDeviceLocale();
      if (_isAvailableLocale(deviceLocale)) {
        return _normalizeLocale(deviceLocale);
      }

      return availableDefaultLocale;
    } catch (e) {
      logWarning('LocalizationService::getInitialLocale:Exception is $e');
      return availableDefaultLocale;
    }
  }

  static Locale? _getCachedLocale() {
    try {
      final languageCacheManager = getBinding<LanguageCacheManager>();
      return languageCacheManager?.getStoredLanguage();
    } catch (e) {
      logWarning('LocalizationService::getCachedLocale: Exception: $e');
      return null;
    }
  }

  static Locale _getDeviceLocale() =>
      WidgetsBinding.instance.platformDispatcher.locale;

  static String supportedLocalesToLanguageTags() {
    final listLanguageTags = supportedLocales.map((locale) => locale.toLanguageTag()).join(', ');
    log('LocalizationService::supportedLocalesToLanguageTags:listLanguageTags: $listLanguageTags');
    return listLanguageTags;
  }

  static void initializeAppLanguage({
    String? serverLanguage,
    OnServerLanguageApplied? onServerLanguageApplied,
  }) {
    log('LocalizationService::initializeAppLanguage:Server language: $serverLanguage, allowed languages: ${AppConfig.allowedLanguageCodes}');
    try {
      // From server
      if (serverLanguage != null &&
          _useServerLocale(
            languageCode: serverLanguage,
            onServerLanguageApplied: onServerLanguageApplied,
          )) {
        return;
      }

      if (_useCachedLocale()) return;

      if (_useDeviceLocale()) return;

      _useDefaultLocale();
    } catch (e) {
      logWarning('LocalizationService::initializeAppLanguage: Exception: $e');
      _useDefaultLocale();
    }
  }

  static void _useDefaultLocale() {
    final currentLocale = Get.locale;
    if (currentLocale == null || !_isAvailableLocale(currentLocale)) {
      changeLocale(availableDefaultLocale);
    }
  }

  static bool _useDeviceLocale() {
    final deviceLocale = _getDeviceLocale();
    log('LocalizationService::_useDeviceLocale: Device locale is $deviceLocale');
    if (_isAvailableLocale(deviceLocale)) {
      changeLocale(deviceLocale);
      return true;
    }
    return false;
  }

  static bool _useCachedLocale() {
    final cachedLocale = _getCachedLocale();
    log('LocalizationService::_useCachedLocale: Cached locale is $cachedLocale');
    if (cachedLocale != null && _isAvailableLocale(cachedLocale)) {
      changeLocale(cachedLocale);
      return true;
    }
    return false;
  }

  static bool _useServerLocale({
    required String languageCode,
    required OnServerLanguageApplied? onServerLanguageApplied,
  }) {
    final serverLocale = _findSupportedLocale(languageCode);
    log('LocalizationService::_useServerLocale: Server locale is $serverLocale');
    if (serverLocale != null && _isAvailableLocale(serverLocale)) {
      changeLocale(serverLocale);
      onServerLanguageApplied?.call(serverLocale);
      return true;
    }
    return false;
  }

  static bool _isAvailableLocale(Locale locale) {
    return _containsLanguage(availableLocales, locale.languageCode);
  }

  static bool _containsLanguage(List<Locale> locales, String languageCode) {
    return locales.any((locale) => locale.languageCode == languageCode);
  }

  static Locale? _findSupportedLocale(String languageCode) {
    return supportedLocales.firstWhereOrNull(
        (supported) => supported.languageCode == languageCode);
  }

  @override
  Map<String, Map<String, String>> get keys => {};
}
