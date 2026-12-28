
import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/utils/email_utils.dart';

import '../../fixtures/capturing_log_handler.dart';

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

      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('mailto:a@b.com, http%3A%2F%2Fexample.com%2F%3E');
      expect(emailUnsubscribe!.httpLinks, isEmpty);
      expect(emailUnsubscribe.mailtoLinks, ['mailto:a@b.com']);
    });

    test('parsingUnsubscribe keeps an http link followed by an RFC 2369 comment', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<https://example.com/unsub?id=1> (Unsubscribe)');
      expect(emailUnsubscribe!.httpLinks, ['https://example.com/unsub?id=1']);
    });

    test('parsingUnsubscribe keeps a comma inside an angle-bracketed http link', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<mailto:a@b.com>, <https://e.com/u?a=1,2>, <http://f.com/x,y>');
      expect(emailUnsubscribe!.httpLinks, ['https://e.com/u?a=1,2', 'http://f.com/x,y']);
    });

    test('parsingUnsubscribe ignores http entries without a host', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<http:example.com>, <https:///unsub>, <mailto:a@b.com>');
      expect(emailUnsubscribe!.httpLinks, isEmpty);
      expect(emailUnsubscribe.mailtoLinks, ['mailto:a@b.com']);
    });

    test('parsingUnsubscribe stops a bare http entry at a stray closing angle bracket', () {
      expect(EmailUtils.parsingUnsubscribe('https://a.com>')!.httpLinks, ['https://a.com']);
      expect(EmailUtils.parsingUnsubscribe('<<>https://a.com>')!.httpLinks, ['https://a.com']);
    });

    test('parsingUnsubscribe ignores http entries that Uri cannot parse', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<https://[::1/unsub>, <mailto:a@b.com>');
      expect(emailUnsubscribe!.httpLinks, isEmpty);
      expect(emailUnsubscribe.mailtoLinks, ['mailto:a@b.com']);
      expect(EmailUtils.parsingUnsubscribe('https://[::1/u'), isNull);
    });

    test('parsingUnsubscribe trims whitespace inside an angle-bracketed http link', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<mailto:a@b.com>,\r\n < https://example.com/unsub >');
      expect(emailUnsubscribe!.httpLinks, ['https://example.com/unsub']);
    });

    test('parsingUnsubscribe drops a line fold inside an angle-bracketed http link', () {
      for (final fold in ['\r\n ', '\r\n\t', '\n  ']) {
        final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<https://example.com/u?t=ab${fold}cd>, <mailto:a@b.com>');
        expect(emailUnsubscribe!.httpLinks, ['https://example.com/u?t=abcd'], reason: fold.codeUnits.toString());
      }
    });

    test('parsingUnsubscribe drops the folds of a raw List-Unsubscribe header as JMAP returns it', () {
      final email = Email.fromJson({
        'id': 'email-1',
        'header:List-Unsubscribe':
          ' <mailto:a@b.com?subject=stop please>,\r\n <https://example.com/u?t=ab\r\n cd\r\n\t&id=1>',
      });
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe(email.listUnsubscribe);
      expect(emailUnsubscribe!.httpLinks, ['https://example.com/u?t=abcd&id=1']);
      expect(emailUnsubscribe.mailtoLinks, ['mailto:a@b.com?subject=stop please']);
    });

    test('parsingUnsubscribe keeps a space that is not a line fold inside an angle-bracketed http link', () {
      for (final MapEntry(key: header, value: httpLink) in {
        '<https://a.com/u?list=Weekly News&id=5>': 'https://a.com/u?list=Weekly News&id=5',
        '<https://a.com/u?list=Weekly News\r\n &id=5>': 'https://a.com/u?list=Weekly News&id=5',
        '<https://a.com/u?list=Weekly \r\n News>': 'https://a.com/u?list=Weekly News',
        '<https://a.com/u?list=Weekly\tNews>': 'https://a.com/u?list=Weekly\tNews',
        '(<https://a.com/u?list=Weekly News>)': 'https://a.com/u?list=Weekly News',
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, [httpLink], reason: header);
      }
    });

    test('parsingUnsubscribe reads the http scheme case-insensitively', () {
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe('<HTTPS://EXAMPLE.COM/U>');
      expect(emailUnsubscribe!.httpLinks, ['HTTPS://EXAMPLE.COM/U']);
    });

    test('parsingUnsubscribe parses a 100 KB header in linear time', () {
      final header = List.filled(4000, '<https://example.com/u?id=12345>').join(', ');
      final stopwatch = Stopwatch()..start();
      final emailUnsubscribe = EmailUtils.parsingUnsubscribe(header);
      expect(emailUnsubscribe!.httpLinks, hasLength(4000));
      // Well-formed entries never backtrack, so this pins the ordinary large
      // header. 10 s keeps the bound far from slow CI machines.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('parsingUnsubscribe parses 100 KB of unclosed angle brackets in linear time', () {
      final stopwatch = Stopwatch()..start();
      expect(EmailUtils.parsingUnsubscribe('<' * 100000), isNull);
      expect(EmailUtils.parsingUnsubscribe('<a' * 50000), isNull);
      // Linear parsing takes milliseconds, a quadratic scan of 100 KB takes minutes.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('parsingUnsubscribe takes the http link after a leading comment or an unclosed entry', () {
      final afterComment = EmailUtils.parsingUnsubscribe('(Use this link to get off the list) <https://example.com/unsub>');
      expect(afterComment!.httpLinks, ['https://example.com/unsub']);

      final afterUnclosed = EmailUtils.parsingUnsubscribe('<mailto:a@b.com, <https://example.com/unsub>');
      expect(afterUnclosed!.httpLinks, ['https://example.com/unsub']);
      expect(afterUnclosed.mailtoLinks, ['mailto:a@b.com']);
    });

    test('parsingUnsubscribe takes a bare http link after a leading comment', () {
      expect(
        EmailUtils.parsingUnsubscribe('(Use this link to get off the list) https://example.com/unsub')!.httpLinks,
        ['https://example.com/unsub'],
      );
      expect(EmailUtils.parsingUnsubscribe('(c)https://example.com/unsub')!.httpLinks, ['https://example.com/unsub']);
      expect(EmailUtils.parsingUnsubscribe('(c)\thttps://example.com/unsub')!.httpLinks, ['https://example.com/unsub']);
    });

    test('parsingUnsubscribe drops a comment after a bare http link', () {
      expect(EmailUtils.parsingUnsubscribe('https://example.com/unsub (one click)')!.httpLinks, ['https://example.com/unsub']);
      expect(
        EmailUtils.parsingUnsubscribe('https://en.wikipedia.org/wiki/Foo_(bar) (c)')!.httpLinks,
        ['https://en.wikipedia.org/wiki/Foo_(bar)'],
      );
    });

    test('parsingUnsubscribe skips nested and escaped parentheses in comments around a bare http link', () {
      expect(
        EmailUtils.parsingUnsubscribe('(a (nested) comment) https://example.com/unsub (b (c))')!.httpLinks,
        ['https://example.com/unsub'],
      );
      expect(EmailUtils.parsingUnsubscribe(r'(c\)) https://example.com/unsub')!.httpLinks, ['https://example.com/unsub']);
      expect(
        EmailUtils.parsingUnsubscribe('(note (nested) https://example.com/help) https://example.com/unsub')!.httpLinks,
        ['https://example.com/unsub'],
      );
    });

    test('parsingUnsubscribe takes every bare http link in the text of an entry', () {
      for (final MapEntry(key: header, value: httpLinks) in {
        'Unsubscribe https://a.com/u': ['https://a.com/u'],
        'https://a.com/u\thttps://b.com/u or HTTPS://c.com/u': ['https://a.com/u', 'https://b.com/u', 'HTTPS://c.com/u'],
        'https://a.com/u (c) x, https://b.com/u )': ['https://a.com/u', 'https://b.com/u'],
        '(unclosed https://a.com/u, https://b.com/u': ['https://a.com/u', 'https://b.com/u'],
        'click(here)https://a.com/u': ['https://a.com/u'],
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, httpLinks, reason: header);
      }
    });

    test('parsingUnsubscribe ends the bare text at a comma or an angle bracket right before a link', () {
      for (final MapEntry(key: header, value: httpLinks) in {
        'Unsubscribe,https://a.com/u': ['https://a.com/u'],
        'Unsubscribe<https://a.com/u>': ['https://a.com/u'],
        'Unsubscribe>https://a.com/u': ['https://a.com/u'],
        'https://a.com/u<https://b.com/u>': ['https://b.com/u'],
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, httpLinks, reason: header);
      }
    });

    test('parsingUnsubscribe takes bare http links only when no link is in angle brackets', () {
      for (final MapEntry(key: header, value: httpLinks) in {
        '<https://a.com/u>, see https://b.com/help': ['https://a.com/u'],
        'See https://b.com/help or <https://a.com/u>': ['https://a.com/u'],
        'https://b.com/1 <https://a.com/1> https://b.com/2 <https://a.com/2>': ['https://a.com/1', 'https://a.com/2'],
        'See https://a.com/u or https://b.com/u': ['https://a.com/u', 'https://b.com/u'],
        'https://a.com/u (not <https://b.com/help>)': ['https://a.com/u'],
        'https://a.com/u (not <mailto:a@b.com>)': ['https://a.com/u'],
        'mailto:a@b.com, https://a.com/u': ['https://a.com/u'],
        '<MAILTO:a@b.com>, https://a.com/u': ['https://a.com/u'],
        '<Unsubscribe> https://a.com/u': ['https://a.com/u'],
        '<mailto> https://a.com/u': ['https://a.com/u'],
        '<see mailto:a@b.com> https://a.com/u': ['https://a.com/u'],
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, httpLinks, reason: header);
      }
    });

    test('parsingUnsubscribe keeps only the angle-bracketed mailto link when an http link is in the text around it', () {
      for (final header in [
        '<mailto:unsub@example.com>, Visit https://example.com/help',
        'https://example.com/help <mailto:unsub@example.com> here',
        '<mailto:unsub@example.com> < https://example.com/help',
      ]) {
        final emailUnsubscribe = EmailUtils.parsingUnsubscribe(header);
        expect(emailUnsubscribe!.httpLinks, isEmpty, reason: header);
        expect(emailUnsubscribe.mailtoLinks, ['mailto:unsub@example.com'], reason: header);
      }
    });

    test('parsingUnsubscribe keeps a bare http link next to an angle-bracketed mailto link that the app cannot use', () {
      for (final mailto in [
        '<mailto:u@h.com\u200B>',
        '<mailto:désabo@h.fr>',
        '<mailto:%zz@h.com>',
        '<mailto://u@h.com:x>',
        '<mai\u200Blto:u@h.com>',
        '<mailto:>',
        '<mailto:?subject=unsub>',
        '<mailto:null>',
        '<mailto:{{unsub}}>',
        '<mailto:u@h.com%2Cnull>',
        'mailto:help@h.com, <mailto:u@h.com>',
      ]) {
        expect(EmailUtils.parsingUnsubscribe('$mailto, https://h.com/u')!.httpLinks, ['https://h.com/u'], reason: mailto);
      }
    });

    test('parsingUnsubscribe ignores a bare http link next to an angle-bracketed mailto link that the app can use', () {
      for (final mailto in [
        '<mailto:u@h.com>',
        '< mailto:u@h.com >',
        '<\u200Bmailto:u@h.com>',
        '<mailto:u%40h.com>',
        '<mailto:u+id=1@h.com?subject=stop, please&body=x>',
        '<mailto:u@h.com%2Cv@h.com>',
        '<mailto:u@localhost>',
        '<Unsubscribe> <mailto:u@h.com> <mailto:>',
        '(mailto:help@h.com), <mailto:u@h.com>',
      ]) {
        expect(EmailUtils.parsingUnsubscribe('$mailto, https://h.com/u')!.httpLinks, isEmpty, reason: mailto);
      }
    });

    test('parsingUnsubscribe reads U+0085 and zero-width characters around a bare http link as whitespace', () {
      for (final blank in ['\u0085', '\u200B', '\u200C', '\u200D', '\uFEFF']) {
        expect(
          EmailUtils.parsingUnsubscribe('${blank}https://a.com/u${blank}https://b.com/u$blank')!.httpLinks,
          ['https://a.com/u', 'https://b.com/u'],
          reason: 'U+${blank.codeUnitAt(0).toRadixString(16)}',
        );
      }
    });

    test('parsingUnsubscribe drops U+0085 and zero-width characters only at the ends of an angle-bracketed http link', () {
      for (final blank in ['\u0085', '\u200B', '\u200C', '\u200D', '\uFEFF']) {
        expect(
          EmailUtils.parsingUnsubscribe('<https://c.com/u$blank>, <$blank https://c.com/${blank}u $blank>')!.httpLinks,
          ['https://c.com/u', 'https://c.com/${blank}u'],
          reason: 'U+${blank.codeUnitAt(0).toRadixString(16)}',
        );
      }
      expect(
        EmailUtils.parsingUnsubscribe('<https://h.ir/لغو\u200Cعضو>')!.httpLinks,
        ['https://h.ir/لغو\u200Cعضو'],
      );
      expect(EmailUtils.parsingUnsubscribe('<\u200B>'), isNull);
    });

    test('parsingUnsubscribe ends a bare http link at a comment that starts right after it', () {
      for (final header in ['https://a.com/u(one click)', 'https://a.com/u(one, click)', 'https://a.com/u(or <https://b.com/u>)']) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, ['https://a.com/u'], reason: header);
      }
    });

    test('parsingUnsubscribe reads a backslash as an escape only inside a comment', () {
      for (final header in [
        r'(c\) https://b.com/help) https://a.com/u',
        r'\(see https://b.com/h) https://a.com/u',
      ]) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, ['https://a.com/u'], reason: header);
      }
    });

    test('parsingUnsubscribe does not open a comment at a parenthesis inside angle brackets', () {
      final withMailto = EmailUtils.parsingUnsubscribe(
        r'<mailto:a@b.com?subject=(> \(see HTTPS://help.example/) https://list.example/unsub',
      );
      expect(withMailto!.httpLinks, isEmpty);
      expect(withMailto.mailtoLinks, ['mailto:a@b.com?subject=(']);

      for (final header in [
        r'<see (> \(see HTTPS://help.example/) https://list.example/unsub',
        '<see (> https://list.example/unsub (see https://help.example/)',
        '<see (> https://list.example/unsub )',
        '<see>(see https://help.example/) https://list.example/unsub',
        '(a <https://help.example/)> https://list.example/unsub',
        '< (see https://help.example/) https://list.example/unsub',
        '<(see https://help.example/) https://list.example/unsub',
      ]) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, ['https://list.example/unsub'], reason: header);
      }
    });

    test('parsingUnsubscribe ignores bare words that only hold or start like an http link', () {
      for (final header in ['see http', 'http://', 'https:/x', 'x-https://a.com/u', '<see https://a.com/u>']) {
        expect(EmailUtils.parsingUnsubscribe(header), isNull, reason: header);
      }
    });

    test('parsingUnsubscribe skips 100 KB of comment parentheses in linear time', () {
      final stopwatch = Stopwatch()..start();
      expect(
        EmailUtils.parsingUnsubscribe('${'(' * 50000}${')' * 50000} https://example.com/unsub')!.httpLinks,
        ['https://example.com/unsub'],
      );
      expect(
        EmailUtils.parsingUnsubscribe('https://example.com/unsub ${'(' * 100000}')!.httpLinks,
        ['https://example.com/unsub'],
      );
      expect(EmailUtils.parsingUnsubscribe('(' * 100000), isNull);
      // Linear parsing takes milliseconds, a quadratic scan of 100 KB takes minutes.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('parsingUnsubscribe does not take a link from inside a comment', () {
      for (final header in [
        '(note, (nested) https://example.com/help, end), <https://example.com/unsub>',
        '(see <https://example.com/help>) <https://example.com/unsub>',
        '<https://example.com/unsub> (or, <https://example.com/help>)',
        '( (see <https://example.com/help>) <https://example.com/unsub>',
      ]) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, ['https://example.com/unsub'], reason: header);
      }
    });

    test('parsingUnsubscribe does not take a mailto link from inside a comment when there is another', () {
      for (final MapEntry(key: header, value: mailtoLinks) in {
        '(see <mailto:help@x.com>) <mailto:unsub@y.com>': ['mailto:unsub@y.com'],
        '(see mailto:help@x.com) <mailto:unsub@y.com>': ['mailto:unsub@y.com'],
        '(mailto:help@x.com)mailto:unsub@y.com': ['mailto:unsub@y.com'],
        '(a) (b) (see (mailto:help@x.com) or mailto:help@y.com) <mailto:unsub@y.com> (mailto:help@z.com)': ['mailto:unsub@y.com'],
        '<mailto:b@y.com>, (<mailto:help@x.com>), mailto:a@y.com, <mailto:c@y.com>': ['mailto:b@y.com', 'mailto:a@y.com', 'mailto:c@y.com'],
        // Not in a comment: the parenthesis is never closed, or part of the link.
        '(unclosed <mailto:unsub@y.com>': ['mailto:unsub@y.com'],
        '<mailto:unsub@y.com?subject=(stop) now>': ['mailto:unsub@y.com?subject=(stop) now'],
        'mailto:unsub@y.com?subject=(stop)': ['mailto:unsub@y.com?subject=(stop)'],
        '<see (mailto:unsub@y.com)>': ['mailto:unsub@y.com)'],
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)!.mailtoLinks, mailtoLinks, reason: header);
      }
    });

    test('parsingUnsubscribe ends a bare mailto link at a comment that follows a blank and is not part of its query', () {
      for (final MapEntry(key: header, value: mailtoLinks) in {
        'mailto:u@h.com (Unsubscribe)': ['mailto:u@h.com'],
        'mailto:u@h.com\t(x)': ['mailto:u@h.com'],
        'mailto:u@h.com\r\n (a, b), <mailto:v@h.com>': ['mailto:u@h.com', 'mailto:v@h.com'],
        '(a) mailto:u@h.com (b) (c)': ['mailto:u@h.com'],
        'mailto:u@h.com (questions?)': ['mailto:u@h.com'],
        'mailto:u@h.com, (a) mailto:v@h.com': ['mailto:u@h.com', 'mailto:v@h.com'],
        'mailto:u@h.com?subject=stop (see https://b.com/help?a=1&to=x)': ['mailto:u@h.com?subject=stop'],
        'mailto:u@h.com?subject=stop (100% free, <https://b.com/help>)': ['mailto:u@h.com?subject=stop'],
        'mailto:u@h.com?subject=stop (see HTTPS://b.com/h?a=1&to=x)': ['mailto:u@h.com?subject=stop'],
        'mailto:u@h.com?subject=stop (see http://b.com/h?a=1&to=x)': ['mailto:u@h.com?subject=stop'],
        // Not after a blank, or maybe part of the query: part of the link.
        'mailto:u@h.com(Unsubscribe)': ['mailto:u@h.com(Unsubscribe)'],
        'mailto:u@h.com?subject=Unsubscribe (list 5)': ['mailto:u@h.com?subject=Unsubscribe (list 5)'],
        'mailto:u%40h.com%3fsubject=stop (list 5)': ['mailto:u%40h.com%3fsubject=stop (list 5)'],
        'mailto:u@h.com?subject=(stop) now': ['mailto:u@h.com?subject=(stop) now'],
        '<mailto:u@h.com?subject=stop (now)>': ['mailto:u@h.com?subject=stop (now)'],
        'mailto:u@h.com?subject=stop (now': ['mailto:u@h.com?subject=stop (now'],
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)!.mailtoLinks, mailtoLinks, reason: header);
      }
    });

    test('parsingUnsubscribe takes the mailto links inside comments when there is no other', () {
      for (final MapEntry(key: header, value: mailtoLinks) in {
        '(see <mailto:unsub@x.com>)': ['mailto:unsub@x.com'],
        '(<mailto:a@x.com>), (<mailto:b@x.com>)': ['mailto:a@x.com', 'mailto:b@x.com'],
      }.entries) {
        final emailUnsubscribe = EmailUtils.parsingUnsubscribe(header);
        expect(emailUnsubscribe!.mailtoLinks, mailtoLinks, reason: header);
        expect(emailUnsubscribe.httpLinks, isEmpty, reason: header);
      }
      // Such a mailto link does not hide a bare http link.
      expect(EmailUtils.parsingUnsubscribe('(<mailto:a@x.com>) https://h.com/u')!.httpLinks, ['https://h.com/u']);
    });

    test('parsingUnsubscribe takes the http links inside comments when nothing outside is usable', () {
      for (final MapEntry(key: header, value: httpLinks) in {
        '(<https://a.com/u>)': ['https://a.com/u'],
        '(<https://a.com/u>), (or (<https://b.com/u>))': ['https://a.com/u', 'https://b.com/u'],
        '(<https://a.com/u?t=ab\r\n cd>)': ['https://a.com/u?t=abcd'],
        '(see https://b.com/help or <https://a.com/u>)': ['https://a.com/u'],
        '(<https://a.com/u>), (<mailto:u@h.com>)': ['https://a.com/u'],
        '(<https://a.com/u>) <Unsubscribe>': ['https://a.com/u'],
        '(<https://a.com/u>) <https:///u>': ['https://a.com/u'],
        '(<https://a.com/u>) <mailto:>': ['https://a.com/u'],
        '(Unsubscribe: https://a.com/u)': ['https://a.com/u'],
        '(https://a.com/Foo_(bar))': ['https://a.com/Foo_(bar)'],
        '(https://a.com/u(one click))': ['https://a.com/u'],
        '(a (b https://a.com/u), https://b.com/u)': ['https://a.com/u', 'https://b.com/u'],
        '(<\u200Bhttps://a.com/u>)': ['https://a.com/u'],
        '(HTTPS://A.COM/U)': ['HTTPS://A.COM/U'],
        '(see (https://a.com/u))': ['https://a.com/u'],
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)?.httpLinks, httpLinks, reason: header);
      }
      for (final header in ['(see x-https://a.com/u)', '(<see https://a.com/u>)', '(<https:///u>)', '(https:///u)']) {
        expect(EmailUtils.parsingUnsubscribe(header), isNull, reason: header);
      }
    });

    test('parsingUnsubscribe takes a usable bracketed mailto link over a bare http link when both are inside comments', () {
      for (final header in ['(see https://b.com/help or <mailto:u@h.com>)', '(<mailto:u@h.com>), (see https://b.com/help)']) {
        final emailUnsubscribe = EmailUtils.parsingUnsubscribe(header)!;
        expect(emailUnsubscribe.httpLinks, isEmpty, reason: header);
        expect(emailUnsubscribe.mailtoLinks, ['mailto:u@h.com'], reason: header);
      }
    });

    test('parsingUnsubscribe reads the links inside comments with the rules used outside', () {
      for (final MapEntry(key: header, value: httpLinks) in {
        // A bracketed http link still comes before a bracketed mailto link.
        '(<https://a.com/u> or <mailto:u@h.com>)': ['https://a.com/u'],
        '(<mailto:u@h.com>), (see <https://a.com/u>)': ['https://a.com/u'],
        // The first mailto link, the one the app opens, is not usable.
        '(see https://b.com/help or <mailto:>)': ['https://b.com/help'],
        '(see https://b.com/help or <mailto:%zz>)': ['https://b.com/help'],
        '(<mailto:not-an-address>), (see https://b.com/help)': ['https://b.com/help'],
        '(see https://b.com/help or <MAILTO:u@h.com>)': ['https://b.com/help'],
        '<mailto:> (see https://b.com/help or <mailto:u@h.com>)': ['https://b.com/help'],
        // A usable mailto link outside hides every link inside comments.
        '<mailto:u@h.com> (see https://b.com/help or <mailto:v@h.com>)': <String>[],
        'mailto:u@h.com (see https://b.com/help or <mailto:v@h.com>)': <String>[],
        '<mailto:u@h.com> (<https://a.com/u> or <mailto:v@h.com>)': <String>[],
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, httpLinks, reason: header);
      }
    });

    test('parsingUnsubscribe does not take an http link from inside a comment when a link outside is usable', () {
      for (final MapEntry(key: header, value: httpLinks) in {
        '(see <https://b.com/help>) <https://a.com/u>': ['https://a.com/u'],
        '(see <https://b.com/help>) https://a.com/u': ['https://a.com/u'],
        '(see <https://b.com/help>) <mailto:u@h.com>': <String>[],
        '<mailto:u@h.com> (see https://b.com/help)': <String>[],
        '(see <https://b.com/help>) mailto:u@h.com': <String>[],
        'mailto:u@h.com (see <https://b.com/help>)': <String>[],
        'mailto:u@h.com?subject=stop (see https://b.com/help)': <String>[],
        'mailto:u@h.com?subject=stop (see <https://b.com/help>)': <String>[],
        'mailto:u@h.com?subject=stop (see https://b.com/help?a=1&to=x)': <String>[],
        'mailto:u@h.com?subject=stop (100% free, https://b.com/help)': <String>[],
        'mailto:u@h.com?subject=stop (see HTTPS://b.com/h?a=1&to=x)': <String>[],
      }.entries) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, httpLinks, reason: header);
      }
    });

    test('parsingUnsubscribe reads 1 MB of http links inside comments in linear time', () {
      final stopwatch = Stopwatch()..start();
      for (final header in [
        '(https://a.com/u)' * 60000,
        '(${'https://a.com/u(' * 60000} ${')' * 60001}',
        '(${'<' * 1000000})<mailto:> (https://a.com/u)',
      ]) {
        final httpLink = EmailUtils.parsingUnsubscribe(header)!.httpLinks.first;
        expect(httpLink == 'https://a.com/u', isTrue, reason: header.substring(0, 20));
      }
      // Linear parsing takes milliseconds, a scan of the header from each link more than 10 s.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('parsingUnsubscribe skips up to 900 KB of comments before a mailto link in linear time', () {
      final stopwatch = Stopwatch()..start();
      for (final comments in ['(mailto:)' * 100000, '(a)' * 100000]) {
        expect(
          EmailUtils.parsingUnsubscribe('$comments<mailto:unsub@y.com>')!.mailtoLinks,
          ['mailto:unsub@y.com'],
        );
      }
      // Linear parsing takes milliseconds, a scan of the header from each comment more than 10 s.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('parsingUnsubscribe takes a bare http link after a comment that holds a comma or angle brackets', () {
      for (final header in [
        '(Use this, please) https://example.com/unsub',
        '(see <x>) https://example.com/unsub',
        r'(a\), b) https://example.com/unsub',
        '(a (b, c)) https://example.com/unsub (d, e)',
      ]) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, ['https://example.com/unsub'], reason: header);
      }
    });

    test('parsingUnsubscribe keeps the http links around an unclosed parenthesis or angle bracket', () {
      for (final header in [
        '(unclosed <https://example.com/unsub>',
        ':( , https://example.com/unsub',
        'https://example.com/unsub (unclosed, mailto:a@b.com',
        'mailto:a@b.com < https://example.com/unsub',
      ]) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, ['https://example.com/unsub'], reason: header);
      }
      expect(
        EmailUtils.parsingUnsubscribe('<https://a.com/u> (unclosed, <https://b.com/u>')!.httpLinks,
        ['https://a.com/u', 'https://b.com/u'],
      );
    });

    test('parsingUnsubscribe takes http links that an angle bracket separates instead of a comma', () {
      for (final header in [
        '<mailto:a@b.com> <https://example.com/unsub>',
        '<mailto:a@b.com>; <https://example.com/unsub>',
        'Unsubscribe <https://example.com/unsub> here',
      ]) {
        expect(EmailUtils.parsingUnsubscribe(header)!.httpLinks, ['https://example.com/unsub'], reason: header);
      }
    });

    test('parsingUnsubscribe scans 100 KB of unclosed or repeated delimiters in linear time', () {
      final stopwatch = Stopwatch()..start();
      for (final delimiters in ['(' * 100000, ',' * 100000, '(a' * 50000, '(<,' * 33000, r'(\(' * 33000, 'a(' * 50000, 'a ' * 50000]) {
        expect(
          EmailUtils.parsingUnsubscribe('<https://example.com/unsub> $delimiters')!.httpLinks,
          ['https://example.com/unsub'],
        );
      }
      // Linear parsing takes milliseconds, a quadratic scan of 100 KB takes minutes.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('parsingUnsubscribe does not log the links', () {
      final logs = CapturingLogHandler();
      AppLoggerRegistry.instance.registerHandler(logs);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);

      for (final header in [
        '<mailto:token@example.com?subject=token>',
        '<mailto:token@example.com?cc=token@example.com&subject=token&body=token>, https://example.com/token',
        '<mailto:token@@example.com>, https://example.com/token',
        '<mailto:%zztoken@example.com>, https://example.com/token',
        '<mailto:u@token.example.1x>, https://example.com/token',
        '<mailto:u@example.com?to=u@token.example.1x>, https://example.com/token',
      ]) {
        logs.records.clear();
        expect(EmailUtils.parsingUnsubscribe(header), isNotNull, reason: header);
        expect(logs.records, isNotEmpty, reason: header);
        expect(logs.records.map((record) => record.rawMessage).join(), isNot(contains('token')), reason: header);
      }
    });

    test('parsingUnsubscribe compares a mailto link with 300 KB of trailing spaces to 300000 entries in linear time', () {
      final stopwatch = Stopwatch()..start();
      expect(
        EmailUtils.parsingUnsubscribe('mailto:a@b.com${' ' * 300000},${'<x>' * 300000} https://example.com/unsub')!.httpLinks,
        ['https://example.com/unsub'],
      );
      // Trimming the mailto link once takes milliseconds, once per entry more than a minute.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('parsingUnsubscribe returns null for input with invalid links', () {
      expect(EmailUtils.parsingUnsubscribe('Invalid link: invalid'), isNull);
    });
  });
}