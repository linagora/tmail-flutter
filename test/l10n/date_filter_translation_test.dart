import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Vietnamese date filter confirms the selection with an action', () {
    final vi = jsonDecode(File('lib/l10n/intl_vi.arb').readAsStringSync())
        as Map<String, dynamic>;
    expect(vi['setDate'], 'Áp dụng');
  });
}
