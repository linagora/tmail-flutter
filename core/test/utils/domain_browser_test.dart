@TestOn('chrome')

import 'package:core/utils/mail/domain.dart';
import 'package:core/utils/mail/mail_address.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Domain.of on web accepts IPv4 domains', () {
    for (final arg in ['127.0.0.1', '[10.0.0.1]']) {
      test(arg, () {
        expect(() => Domain.of(arg), returnsNormally);
      });
    }
  });

  test('MailAddress.validateAddress on web accepts an IPv4 domain', () {
    expect(() => MailAddress.validateAddress('user@10.42.0.1'), returnsNormally);
  });

  group('Domain.of on web rejects an invalid IPv4 domain', () {
    for (final arg in ['01.02.03.04', '256.1.1.1', '1.2.3.4.5']) {
      test(arg, () {
        expect(() => Domain.of(arg), throwsArgumentError);
      });
    }
  });
}
