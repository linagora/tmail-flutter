import 'dart:convert';
import 'dart:io';

import 'package:date_format/date_format.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/japanese_date_locale.dart';
import 'package:tmail_ui_user/main/localizations/language_code_constants.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

Map<String, dynamic> _arb(String locale) =>
    jsonDecode(File('lib/l10n/intl_$locale.arb').readAsStringSync())
        as Map<String, dynamic>;

Set<String> _keys(Map<String, dynamic> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

final _placeholder = RegExp(r'\{(\w+)');

void main() {
  group('Japanese localization', () {
    test('ja is a supported language and locale', () {
      expect(LocalizationService.supportedLanguageCodes,
          contains(LanguageCodeConstants.japanese));
      expect(LocalizationService.supportedLocales,
          contains(const Locale('ja', 'JP')));
    });

    test('intl_ja.arb covers every key of intl_en.arb', () {
      final en = _arb('en');
      final ja = _arb('ja');
      expect(_keys(ja), _keys(en));
    });

    test('intl_ja.arb keeps the placeholders of the English messages', () {
      final en = _arb('en');
      final ja = _arb('ja');
      for (final key in _keys(en)) {
        final enNames = _placeholder
            .allMatches(en[key] as String)
            .map((m) => m.group(1)!)
            .where((n) => RegExp(r'^[a-z]\w*$').hasMatch(n))
            .toSet();
        final jaNames = _placeholder
            .allMatches(ja[key] as String)
            .map((m) => m.group(1)!)
            .where((n) => RegExp(r'^[a-z]\w*$').hasMatch(n))
            .toSet();
        expect(jaNames.containsAll(enNames.where((n) => n != 'plural')), isTrue,
            reason: key);
      }
    });

    test('Japanese date locale formats month, weekday and meridiem', () {
      const locale = JapaneseDateLocale();
      expect(
        formatDate(DateTime(2026, 12, 7, 15, 4), [m, ' ', MM, ' ', DD, ' ', am],
            locale: locale),
        '12 12月 月曜日 午後',
      );
    });
  });
}
