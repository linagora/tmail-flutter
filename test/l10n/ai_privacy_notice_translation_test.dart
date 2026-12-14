import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

Map<String, dynamic> _arb(String locale) =>
    jsonDecode(File('lib/l10n/intl_$locale.arb').readAsStringSync())
        as Map<String, dynamic>;

const _keys = [
  'aiLabelCategorizationSettingExplanation',
  'aiScribeSettingExplanation',
  'aiPrivacyNotice',
  'opensInNewTab',
  'opensInBrowser',
];

void main() {
  final english = _arb('messages');

  for (final locale in LocalizationService.supportedLocales) {
    final arbName = locale.languageCode == 'pt' ? 'pt_BR' : locale.languageCode;

    test('$locale has every AI privacy string', () {
      final arb = _arb(arbName);

      for (final key in _keys) {
        expect(arb[key], isA<String>(), reason: key);
        expect((arb[key] as String).trim(), isNotEmpty, reason: key);
        if (locale.languageCode != 'en') {
          expect(arb[key], isNot(english[key]), reason: '$key is not translated');
        }
      }
    });
  }
}
