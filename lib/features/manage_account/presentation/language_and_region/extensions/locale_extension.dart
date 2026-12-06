
import 'package:flutter/widgets.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

extension LocaleExtension on Locale {

  String getLanguageNameByCurrentLocale(AppLocalizations appLocalizations) {
    switch(languageCode) {
      case 'fr':
        return appLocalizations.languageFrench;
      case 'en':
        return appLocalizations.languageEnglish;
      case 'vi':
        return appLocalizations.languageVietnamese;
      case 'ru':
        return appLocalizations.languageRussian;
      case 'ar':
        return appLocalizations.languageArabic;
      case 'it':
        return appLocalizations.languageItalian;
      case 'de':
        return appLocalizations.languageGerman;
      case 'mn':
        return appLocalizations.languageMongolian;
      case 'pt':
        return appLocalizations.languageBrazilianPortuguese;
      case 'ja':
        return appLocalizations.languageJapanese;
      default:
        return '';
    }
  }

  String getSourceLanguageName() {
    switch(languageCode) {
      case 'fr':
        return 'Français';
      case 'en':
        return 'English';
      case 'de':
        return 'Deutsch';  
      case 'vi':
        return 'Tiếng Việt';
      case 'ru':
        return 'Русский';
      case 'ar':
        return 'عربي';
      case 'it':
        return 'Italiano';
      case 'mn':
        return 'Монгол';
      case 'pt':
        return 'Português (Brasil)';
      case 'ja':
        return '日本語';
      default:
        return '';
    }
  }
}
