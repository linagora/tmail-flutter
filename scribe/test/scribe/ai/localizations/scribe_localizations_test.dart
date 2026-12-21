import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:scribe/scribe/ai/localizations/scribe_localizations.dart';

void main() {
  group('ScribeLocalizations.load', () {
    test('loads the Japanese catalog for ja', () async {
      final localizations = await ScribeLocalizations.load(const Locale('ja'));

      Intl.withLocale('ja', () {
        expect(localizations.languageGerman, 'ドイツ語');
        expect(localizations.languageMongolian, 'モンゴル語');
        expect(localizations.languageSpanish, 'スペイン語');
        expect(localizations.languageItalian, 'イタリア語');
      });
    });

    test('falls back to English for an unsupported language', () async {
      final localizations = await ScribeLocalizations.load(const Locale('ko'));

      Intl.withLocale('ko', () {
        expect(localizations.languageGerman, 'German');
      });
    });
  });
}
