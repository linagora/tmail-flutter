import 'package:core/domain/extensions/datetime_extension.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void main() {
  group('DateTimeExtension → Japanese patterns', () {
    setUpAll(() => initializeDateFormatting('ja'));

    final thisYear = DateTime(DateTime.now().year, 12, 7, 15, 4);
    final pastYear = DateTime(2020, 1, 4, 9, 5);

    for (final locale in ['ja', 'ja-JP', 'ja_JP']) {
      test('email view writes month before day in $locale', () {
        final pattern = thisYear.toPatternForEmailView(locale: locale);

        expect(DateFormat(pattern, 'ja').format(thisYear), '12月7日 15:04');
      });

      test('email view writes the year first for a past year in $locale', () {
        final pattern = pastYear.toPatternForEmailView(locale: locale);

        expect(DateFormat(pattern, 'ja').format(pastYear), '2020年1月4日 9:05');
      });

      test('printing writes the year first in $locale', () {
        final pattern = thisYear.toPatternForPrinting(locale);

        expect(
          DateFormat(pattern, 'ja').format(thisYear),
          '${thisYear.year}年12月7日 15:04',
        );
      });
    }

    test('other locales keep their patterns', () {
      expect(thisYear.toPatternForEmailView(locale: 'fr-FR'), 'dd MMM, hh:mm a');
      expect(pastYear.toPatternForEmailView(locale: 'vi-VN'), 'dd MMM yyyy, hh:mm a');
      expect(thisYear.toPatternForPrinting('en-US'), 'MMM dd y, HH:mm');
      expect(thisYear.toPatternForPrinting('fr-FR'), 'dd MMM y, HH:mm');
    });
  });
}
