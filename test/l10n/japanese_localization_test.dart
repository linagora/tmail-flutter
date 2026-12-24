import 'dart:convert';
import 'dart:io';

import 'package:date_format/date_format.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/language_and_region/extensions/locale_extension.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/japanese_date_locale.dart';
import 'package:tmail_ui_user/main/localizations/language_code_constants.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/utils/app_utils.dart';

Map<String, dynamic> _readArb(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

Set<String> _keys(Map<String, dynamic> arb) =>
    arb.keys.where((key) => !key.startsWith('@')).toSet();

Set<String> _declaredPlaceholders(Map<String, dynamic> source, String key) {
  final metadata = source['@$key'] as Map<String, dynamic>?;
  final placeholders = metadata?['placeholders'] as Map<String, dynamic>?;
  return placeholders?.keys.toSet() ?? {};
}

// ASCII only on purpose: Japanese text inside ICU branches is not a placeholder.
final _placeholderName = RegExp(r'\{([A-Za-z_]\w*)[,}]');

Set<String> _usedPlaceholders(String message) =>
    _placeholderName.allMatches(message).map((match) => match.group(1)!).toSet();

final _pluralSelector = RegExp(r'(=\d+|zero|one|two|few|many|other)\{');

Set<String> _pluralSelectors(String message) =>
    _pluralSelector.allMatches(message).map((match) => match.group(1)!).toSet();

/// Every count but 1 reads the `other` branch, so it must keep its own placeholders.
Set<String> _otherBranchPlaceholders(String message) =>
    _usedPlaceholders(message.substring(message.lastIndexOf('other{') + 'other{'.length));

/// The placeholders of the `=1` branch, which ends where `other{` starts.
Set<String> _oneBranchPlaceholders(String message) {
  final start = message.indexOf('=1{');
  if (start < 0) return {};
  return _usedPlaceholders(message.substring(start + '=1{'.length, message.lastIndexOf('other{')));
}

/// Japanese has to cover every source key, keep its placeholders and carry
/// no key the source no longer has.
void _expectCatalogMatchesSource({
  required String sourcePath,
  required String japanesePath,
}) {
  final source = _readArb(sourcePath);
  final japanese = _readArb(japanesePath);

  expect(_keys(source).difference(_keys(japanese)), isEmpty,
      reason: 'keys missing from $japanesePath');
  expect(_keys(japanese).difference(_keys(source)), isEmpty,
      reason: 'obsolete keys in $japanesePath');

  for (final key in _keys(source)) {
    final sourceMessage = source[key] as String;
    final japaneseMessage = japanese[key] as String;
    final declared = _declaredPlaceholders(source, key);
    final used = _usedPlaceholders(japaneseMessage);

    expect(japaneseMessage.trim(), isNotEmpty, reason: key);
    expect(used.containsAll(declared), isTrue, reason: '$key misses a placeholder');
    expect(declared.containsAll(used), isTrue, reason: '$key adds a placeholder');
    if (sourceMessage.contains(',plural,')) {
      expect(japaneseMessage, contains(',plural,'), reason: key);
      expect(japaneseMessage, contains('other{'), reason: key);
      expect(_pluralSelectors(japaneseMessage), _pluralSelectors(sourceMessage),
          reason: '$key has different plural branches');
      expect(_otherBranchPlaceholders(japaneseMessage), _otherBranchPlaceholders(sourceMessage),
          reason: '$key loses a placeholder in its other branch');
      expect(_oneBranchPlaceholders(japaneseMessage), _oneBranchPlaceholders(sourceMessage),
          reason: '$key loses a placeholder in its =1 branch');
    }
  }
}

void main() {
  group('Japanese localization', () {
    tearDown(() {
      Get.locale = null;
      Intl.defaultLocale = null;
    });

    test('ja is a supported language and locale', () {
      expect(LocalizationService.supportedLanguageCodes,
          contains(LanguageCodeConstants.japanese));
      expect(LocalizationService.supportedLocales,
          contains(const Locale('ja', 'JP')));
    });

    test('intl_ja.arb matches the intl_messages.arb source catalog', () {
      _expectCatalogMatchesSource(
        sourcePath: 'lib/l10n/intl_messages.arb',
        japanesePath: 'lib/l10n/intl_ja.arb',
      );
    });

    test('Scribe intl_ja.arb matches the Scribe intl_messages.arb source catalog', () {
      _expectCatalogMatchesSource(
        sourcePath: 'scribe/lib/scribe/ai/l10n/intl_messages.arb',
        japanesePath: 'scribe/lib/scribe/ai/l10n/intl_ja.arb',
      );
    });

    test('Workplace app_ja.arb matches the app_en.arb template', () {
      _expectCatalogMatchesSource(
        sourcePath: 'workplace/lib/l10n/app_en.arb',
        japanesePath: 'workplace/lib/l10n/app_ja.arb',
      );
    });

    test('Japanese AI explanations say what is sent to the AI service', () {
      final japanese = _readArb('lib/l10n/intl_ja.arb');

      expect(japanese['aiScribeSettingExplanation'],
          allOf(contains('AI サービスに送信'), contains('引用されたメッセージを含め')));
      expect(japanese['aiLabelCategorizationSettingExplanation'],
          allOf(contains('AI サービスに送信'), contains('オフ')));
    });

    test('Japanese Save all texts keep each outcome and action apart', () {
      final japanese = _readArb('lib/l10n/intl_ja.arb');

      expect(japanese['saveRunSaved'], allOf(contains('保存しました'), isNot(contains('できませんでした'))));
      expect(japanese['saveRunNotSaved'], contains('保存できませんでした'));
      expect(japanese['saveRunNotConfirmed'], contains('保存を確認できませんでした'));
      expect(japanese['saveAllToDrive'], contains('すべて'));
      expect(japanese['stopSaving'], contains('中止'));
    });

    test('AppLocalizations loads the Japanese catalog for ja_JP', () async {
      final localizations = await AppLocalizations.load(const Locale('ja', 'JP'));

      expect(localizations.languageJapanese, '日本語');
      expect(localizations.confirm, '確認');
    });

    test('AppLocalizations falls back to the English Japanese name', () {
      expect(AppLocalizations().languageJapanese, 'Japanese');
    });

    test('ja locale shows the Japanese language name', () {
      const locale = Locale('ja', 'JP');

      expect(locale.getSourceLanguageName(), '日本語');
      expect(locale.getLanguageNameByCurrentLocale(AppLocalizations()), 'Japanese');
    });

    test('AppUtils.getCurrentDateLocale returns the Japanese date locale for ja', () {
      Get.locale = const Locale('ja', 'JP');

      expect(AppUtils.getCurrentDateLocale(), isA<JapaneseDateLocale>());
    });

    test('an attendee without a name gets no honorific', () {
      final japanese = _readArb('lib/l10n/intl_ja.arb');

      expect(
        '${japanese['anAttendee']}${japanese['messageEventActionBannerAttendeeAccepted']}',
        '出席者 がこの招待を承諾しました',
      );
    });

    test('Japanese date locale formats months, weekdays and meridiem', () {
      const locale = JapaneseDateLocale();
      final monday = DateTime(2026, 12, 7, 15, 4);
      final sundayMorning = DateTime(2026, 1, 4, 9, 0);

      expect(formatDate(monday, [M, ' ', MM, ' ', D, ' ', DD, ' ', am], locale: locale),
          '12月 12月 月 月曜日 午後');
      expect(formatDate(sundayMorning, [M, ' ', MM, ' ', D, ' ', DD, ' ', am], locale: locale),
          '1月 1月 日 日曜日 午前');
    });
  });
}
