import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _arb(String locale) =>
    jsonDecode(File('lib/l10n/intl_$locale.arb').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('vi preferences is "Tùy chọn", not the settings string', () {
    final vi = _arb('vi');
    expect(vi['preferences'], 'Tùy chọn');
    expect(vi['preferences'], isNot(vi['settings']));
  });

  test('mn preferences is "Сонголтууд", not the settings string', () {
    final mn = _arb('mn');
    expect(mn['preferences'], 'Сонголтууд');
    expect(mn['preferences'], isNot(mn['settings']));
  });

  test('settings and other locales keep their translations', () {
    expect(_arb('vi')['settings'], 'Cài đặt');
    expect(_arb('mn')['settings'], 'Тохиргоо');
    expect(_arb('messages')['preferences'], 'Preferences');
    for (final l in ['de', 'fr', 'ga', 'id', 'pt_BR', 'ru', 'uk', 'zh_Hans']) {
      final arb = _arb(l);
      expect(arb['preferences'], isNot(arb['settings']), reason: l);
    }
  });
}
