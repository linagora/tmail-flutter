import 'package:date_format/date_format.dart';

/// Japanese month/day names for `date_format` (the package ships no ja locale).
class JapaneseDateLocale implements DateLocale {
  const JapaneseDateLocale();

  /// 2026年12月7日(月)
  static const List<String> dateFormats = [
    yyyy, '年', m, '月', d, '日(', D, ')',
  ];

  /// 15:04
  static const List<String> timeFormats = [H, ':', nn];

  @override
  final List<String> monthsShort = const [
    '1月', '2月', '3月', '4月', '5月', '6月',
    '7月', '8月', '9月', '10月', '11月', '12月',
  ];

  @override
  final List<String> monthsLong = const [
    '1月', '2月', '3月', '4月', '5月', '6月',
    '7月', '8月', '9月', '10月', '11月', '12月',
  ];

  // Monday first, like the other locales of the package.
  @override
  final List<String> daysShort = const ['月', '火', '水', '木', '金', '土', '日'];

  @override
  final List<String> daysLong = const [
    '月曜日', '火曜日', '水曜日', '木曜日', '金曜日', '土曜日', '日曜日',
  ];

  @override
  String get am => '午前';

  @override
  String get pm => '午後';
}
