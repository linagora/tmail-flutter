/// Japanese writes dates year first with a unit after each number, so the
/// day-first patterns of the other locales read in the wrong order.
class JapaneseDatePattern {
  const JapaneseDatePattern._();

  static const String monthDayTime = 'M月d日 H:mm';
  static const String yearMonthDayTime = 'y年M月d日 H:mm';

  /// Whether [locale] (`ja`, `ja-JP` or `ja_JP`) is Japanese.
  static bool isJapanese(String? locale) =>
      locale?.split(RegExp('[-_]')).first == 'ja';
}
