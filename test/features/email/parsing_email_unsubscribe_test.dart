
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/email/presentation/utils/email_utils.dart';

void main() {
  group('parsing email unsubscribe test', () {
    test('parsingUnsubscribe returns null for empty input', () {
      expect(EmailUtils.parsingUnsubscribe(''), isNull);
    });

    test('parsingUnsubscribe returns null for input without links', () {
      expect(EmailUtils.parsingUnsubscribe('Some text without links'), isNull);
    });

    test('parsingUnsubscribe parses mailto links', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<mailto:user@example.com>');
      expect(emailUnsubscribe, isNotNull);
      expect(emailUnsubscribe!.mailtoLinks, contains('mailto:user@example.com'));
      expect(emailUnsubscribe.httpLinks, isEmpty);
    });

    test('parsingUnsubscribe parses http links', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<http://example.com>');
      expect(emailUnsubscribe, isNotNull);
      expect(emailUnsubscribe!.httpLinks, contains('http://example.com'));
      expect(emailUnsubscribe.mailtoLinks, isEmpty);
    });

    test('parsingUnsubscribe parses https links', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<https://example.com>');
      expect(emailUnsubscribe, isNotNull);
      expect(emailUnsubscribe!.httpLinks, contains('https://example.com'));
      expect(emailUnsubscribe.mailtoLinks, isEmpty);
    });

    test('parsingUnsubscribe parses both http and https links', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<http://example.com>, <https://example.com>');
      expect(emailUnsubscribe, isNotNull);
      expect(emailUnsubscribe!.httpLinks, containsAll(['http://example.com', 'https://example.com']));
      expect(emailUnsubscribe.mailtoLinks, isEmpty);
    });

    test('parsingUnsubscribe parses both mailto and http links', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<mailto:support@example.com>, <http://example.com>');
      expect(emailUnsubscribe, isNotNull);
      expect(emailUnsubscribe!.mailtoLinks, contains('mailto:support@example.com'));
      expect(emailUnsubscribe.httpLinks, contains('http://example.com'));
    });

    test('parsingUnsubscribe parses both mailto and http links without <>', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('mailto:support@example.com, http://example.com');
      expect(emailUnsubscribe, isNotNull);
      expect(emailUnsubscribe!.mailtoLinks, contains('mailto:support@example.com'));
      expect(emailUnsubscribe.httpLinks, contains('http://example.com'));
    });

    test('parsingUnsubscribe parses more mailto and http links', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<mailto:support@example.com>, <http://example.com>, <http://example2.com>, <http://example3.com>, <mailto:support@example2.com>, <mailto:support@example3.com>');
      expect(emailUnsubscribe, isNotNull);
      expect(emailUnsubscribe!.mailtoLinks, containsAll(['mailto:support@example.com', 'mailto:support@example2.com', 'mailto:support@example3.com']));
      expect(emailUnsubscribe.httpLinks, containsAll(['http://example.com', 'http://example2.com', 'http://example3.com']));
    });

    test('parsingUnsubscribe does not take http text inside a mailto link as an http link', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<mailto:unsub-http@example.com>');
      expect(emailUnsubscribe, isNotNull);
      expect(emailUnsubscribe!.mailtoLinks, ['mailto:unsub-http@example.com']);
      expect(emailUnsubscribe.httpLinks, isEmpty);
    });

    test('parsingUnsubscribe ignores entries that only start with http', () {
      expect(EmailUtils.parsingUnsubscribe('<https@example.com>'), isNull);

      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<mailto:a@b.com>, http%3A%2F%2Fexample.com%2F%3E');
      expect(emailUnsubscribe!.httpLinks, isEmpty);
      expect(emailUnsubscribe.mailtoLinks, ['mailto:a@b.com']);
    });

    test('parsingUnsubscribe keeps an http link followed by an RFC 2369 comment', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<https://example.com/unsub?id=1> (Unsubscribe)');
      expect(emailUnsubscribe!.httpLinks, ['https://example.com/unsub?id=1']);
    });

    test('parsingUnsubscribe keeps a comma inside an angle-bracketed http link', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<mailto:a@b.com>, <https://e.com/u?a=1,2>, http://f.com/x');
      expect(emailUnsubscribe!.httpLinks, ['https://e.com/u?a=1,2', 'http://f.com/x']);
    });

    test('parsingUnsubscribe parses a 100 KB header in linear time', () {
      final header = List.filled(4000, '<https://example.com/u?id=12345>').join(', ');
      final stopwatch = Stopwatch()..start();
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe(header);
      expect(emailUnsubscribe!.httpLinks, hasLength(4000));
      // Linear parsing takes milliseconds; a quadratic scan of 100 KB takes
      // minutes, so the bound stays far from slow CI machines.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('parsingUnsubscribe returns null for input with invalid links', () {
      expect(EmailUtils.parsingUnsubscribe('Invalid link: invalid'), isNull);
    });
  });
}