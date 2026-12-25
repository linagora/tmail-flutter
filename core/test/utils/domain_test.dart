
import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:core/utils/mail/address_logging.dart';
import 'package:core/utils/mail/domain.dart';
import 'package:flutter_test/flutter_test.dart';

class _CapturingLogHandler extends LogHandler {
  final List<LogRecord> records = [];

  @override
  void handle(LogRecord record) => records.add(record);
}

void main() {
  test('Domain.of(args) should not be case sensitive', () {
    expect(Domain.of('Domain'), equals(Domain.of('domain')));
  });

  group('Domain.of(arg) should throw an ArgumentError with a list of invalid domains', () {
    final listDomainInValid = [
      'domain\$bad.com',
      '',
      'aab..ddd',
      'aab.cc.1com',
      'abc.abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd.com',
      'domain\$bad.com',
      'domain/bad.com',
      'domain\\bad.com',
      'domain@bad.com',
      'domain@bad.com',
      'domain%bad.com',
      '#domain.com',
      'bad-.com',
      'bad_.com',
      '-bad.com',
      'bad_.com',
      '[domain.tld',
      'domain.tld]',
      'a[aaa]a',
      '[aaa]a',
      'a[aaa]',
      '[]',
      '131m',
      '2m',
      'euples.4',
      '#1',
      '#111111',
      '1.2.3.4.5',
      '01.02.03.04',
      '256.1.1.1'
    ];
    for (var arg in listDomainInValid) {
      test(arg, () {
        expect(() => Domain.of(arg), throwsArgumentError);
      });
    }
  });

  group('Domain.of(arg) should not throw any exceptions with the list of valid domains', () {
    final listDomainValid = [
      '127.0.0.1',
      'domain.tld',
      'do-main.tld',
      'do_main.tld',
      'ab.dc.de.fr',
      '123.456.789.a23',
      'acv.abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc.fr',
      'ab--cv.fr',
      'ab__cd.fr',
      'domain',
      '[domain]',
      '127.0.0.1',
      '[127.0.0.1]'
    ];
    for (var arg in listDomainValid) {
      test(arg, () {
        expect(() => Domain.of(arg), returnsNormally);
      });
    }
  });

  test('Domain.of(args) should remove brackets', () {
    expect(Domain.of('[domain]'), equals(Domain.of('domain')));
  });

  test('Domain.of(args) should throw ArgumentError when args is null', () {
    expect(() => Domain.of(null), throwsArgumentError);
  });

  test('Domain.of(args) should allow 253 long domain', () {
    expect(Domain.of('${'aaaaaaaaa.' * 25}aaa').domainName.length, 253);
  });

  test('Domain.of(args) should throw ArgumentError when too long', () {
    expect(() => Domain.of('a' * 254), throwsArgumentError);
  });

  test('Domain.of(args) should throw ArgumentError when 254 long with valid parts', () {
    expect(() => Domain.of('${'aaaaaaaaa.' * 25}aaaa'), throwsArgumentError);
  });

  test('Domain.of(args) should log an invalid IP address unless logging is disabled', () {
    final logs = _CapturingLogHandler();
    AppLoggerRegistry.instance.registerHandler(logs);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);

    expect(() => Domain.of('example.1x', logging: AddressLogging.disabled), throwsA(anything));
    expect(logs.records, isEmpty);

    expect(() => Domain.of('example.1x'), throwsA(anything));
    expect(logs.records.single.rawMessage, contains('example.1x'));
  });
}
