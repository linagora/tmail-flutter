import 'package:core/utils/mail/mail_address.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/routes/mailto_address_parser.dart';
import 'package:tmail_ui_user/main/routes/route_utils.dart';

/// Every way a recipient enters the app from a `mailto:` link, crossed with every kind of address.
void main() {
  /// The app receives a clicked link as a [Uri], which normalizes some escapes.
  String clicked(String link) => Uri.parse(link).toString();

  /// An address written as it is in a link, where a `#` would start a fragment.
  String inLink(String address) => address.replaceAll('#', '%23');

  /// Flutter replaces the URL of the page with this one before the app reads it (`WidgetsApp.didPushRouteInformation`).
  String rewritten(String url) {
    final uri = Uri.parse(url);
    final route = Uri.decodeComponent(Uri(path: uri.path, queryParameters: uri.queryParametersAll).toString());
    return Uri.parse('${uri.origin}$route').toString();
  }

  const rewrittenBareAddress = 'an address without scheme once Flutter rewrote the page';

  final linksOf = <String, String Function(String address)>{
    'a clicked link': (address) => clicked('mailto:${inLink(address)}'),
    'a clicked link with a query': (address) => clicked('mailto:${inLink(address)}?subject=Hello'),
    'a clicked link that encodes its address': (address) => clicked('mailto:${Uri.encodeComponent(address)}'),
    'the to parameter': (address) => clicked('mailto:?to=${inLink(address)}'),
    'the encoded to parameter': (address) => clicked('mailto:?to=${Uri.encodeComponent(address)}'),
    'the browser handler': (address) =>
        'https://mail.example.com/mailto/?uri=${Uri.encodeComponent('mailto:${inLink(address)}')}',
    'the browser handler with a query': (address) =>
        'https://mail.example.com/mailto/?uri=${Uri.encodeComponent('mailto:${inLink(address)}?subject=Hello')}',
    'an address without scheme': (address) =>
        'https://mail.example.com/mailto?uri=${Uri.encodeComponent(address)}',
    rewrittenBareAddress: (address) =>
        rewritten('https://mail.example.com/mailto?uri=${Uri.encodeComponent(address)}'),
    'a page of the app': (address) =>
        rewritten('https://mail.example.com${RouteUtils.composerRouteOf(clicked('mailto:${inLink(address)}'))}'),
    'a page of the app with a query': (address) => rewritten(
        'https://mail.example.com${RouteUtils.composerRouteOf(clicked('mailto:${inLink(address)}?subject=Hello'))}'),
    'a page of the app with the to parameter': (address) =>
        rewritten('https://mail.example.com${RouteUtils.composerRouteOf(clicked('mailto:?to=${inLink(address)}'))}'),
  };

  String recipientOf(String link) => RouteUtils.generateNavigationRouterFromMailtoLink(link)
      .listEmailAddress!
      .map((recipient) => recipient.email ?? '')
      .single;

  String typed(String address) => MailAddress.validateAddress(address).asEncodedString();

  void expectStableWhenTyped(String recipient) {
    expect(typed(recipient), recipient, reason: 'copied from its chip then pasted');
  }

  const folderNames = [
    'Reports',
    'My Folder',
    'Công việc',
    'a+b',
    'x@y',
    'a,b',
    '50%',
    '100%AB',
    '5%E9',
    'a+50%',
    'a*b',
    '*',
    '#todo',
    'C#',
    'R&D',
    'a=b',
    "d'été (2026)",
    '"quoted"',
    'Why?',
    'Why?subject=x',
    'Why@team?subject=x',
    'a:b;c<d>[e]',
    'x:y',
  ];

  for (final MapEntry(key: source, value: linkOf) in linksOf.entries) {
    group('A folder address from $source', () {
      for (final name in folderNames) {
        test('SHOULD reach the folder $name', () {
          final recipient = recipientOf(linkOf('bob+${MailAddress.customUriEncode(name)}@example.com'));

          // The backend URL-decodes the details before it looks for the folder.
          final details = MailAddress.validateAddress(recipient).getLocalPartDetails()!;
          expect(Uri.decodeComponent(details), name, reason: recipient);
          expect(recipient, 'bob+$details@example.com');
          expectStableWhenTyped(recipient);
        });
      }
    });

    group('An address that is no folder address from $source', () {
      for (final address in [
        'alice@example.com',
        'support+tmail@example.com',
        'leave+t=abc@list.com',
        'me+shop+2024@example.com',
        'leave+a+b=@list.com',
        'bounce+bob=example.com@list.com',
        // Flutter writes the `#` as it is, so the rest of the address is lost as a fragment.
        if (source != rewrittenBareAddress) 'team#1@example.com',
      ]) {
        test('SHOULD keep $address as written', () {
          expect(recipientOf(linkOf(address)), address);
          expectStableWhenTyped(address);
        });
      }
    });
  }

  // Without a further encoding, `50%2520off` reads as the folder `50 off` of a link that encodes its `%`.
  for (final source in ['a clicked link that encodes its address', 'the encoded to parameter']) {
    for (final name in ['50%20off', 'a%2Bb', 'Q%41']) {
      test('A folder address from $source SHOULD reach the folder $name, which reads as encoded', () {
        final address = 'bob+${MailAddress.customUriEncode(name)}@example.com';

        expect(recipientOf(linksOf[source]!(address)), address);
        expectStableWhenTyped(address);
      });
    }
  }

  group('The parameters of a link', () {
    ({List<String> cc, List<String> bcc, String? subject, String? body}) open(String link) {
      final router = RouteUtils.generateNavigationRouterFromMailtoLink(link);
      return (
        cc: router.cc?.map((recipient) => recipient.email ?? '').toList() ?? [],
        bcc: router.bcc?.map((recipient) => recipient.email ?? '').toList() ?? [],
        subject: router.subject,
        body: router.body,
      );
    }

    for (final prefix in ['mailto:alice@example.com?', 'https://mail.example.com/mailto?uri=mailto:alice@example.com?']) {
      test('SHOULD keep each cc and bcc of $prefix', () {
        final router = open('${prefix}cc=bob+My%20Folder@example.com,bob+a%2Cb@example.com&bcc=bob+Reports@example.com');

        expect(router.cc, ['bob+My%20Folder@example.com', 'bob+a%2Cb@example.com']);
        expect(router.bcc, ['bob+Reports@example.com']);
      });

      test('SHOULD still read a plus as a space in the subject and body of $prefix', () {
        final router = open('${prefix}subject=Hello+World&body=l1%0Al2%0D%0Al3+end');

        expect(router.subject, 'Hello World');
        expect(router.body, 'l1\nl2\r\nl3 end');
      });
    }

    for (final (link, expected) in [
      ('mailto:a@b.com?cc=x@y.com,+z@y.com', ['x@y.com', 'z@y.com']),
      ('mailto:a@b.com?cc=x%40y.com%2C+z%40y.com', ['x@y.com', 'z@y.com']),
      ('mailto:a@b.com?cc=x%40y.com%2c+z%40y.com', ['x@y.com', 'z@y.com']),
      ('mailto:a@b.com?cc=+z@y.com', ['z@y.com']),
      ('https://mail.example.com/mailto?uri=mailto:a@b.com?cc=x@y.com,+z@y.com', ['x@y.com', 'z@y.com']),
      ('mailto:a@b.com?cc=x@y.com,%2Bz@y.com', ['x@y.com', '+z@y.com']),
      ('mailto:a@b.com?cc=bob+a%2C+b@y.com', ['bob+a%2C%20b@y.com']),
    ]) {
      test('SHOULD read as a space the plus before an address of $link', () {
        expect(open(link).cc.map((email) => email.trim()), expected);
        expect(open(link.replaceFirst('cc=', 'bcc=')).bcc.map((email) => email.trim()), expected);
        final to = RouteUtils.generateNavigationRouterFromMailtoLink(
          link.replaceFirst('a@b.com?cc=', '?to='));
        expect(to.listEmailAddress?.map((recipient) => recipient.email?.trim()), expected);
      });
    }

    test('SHOULD keep the plus that starts the address of the path', () {
      expect(recipientOf('mailto:+x@example.com'), '+x@example.com');
    });

    test('SHOULD use the last of a repeated parameter', () {
      expect(open('mailto:alice@example.com?cc=x@example.com&cc=y@example.com').cc, ['y@example.com']);
    });

    test('SHOULD ignore a parameter without value or in upper case', () {
      final router = open('mailto:alice@example.com?bcc&CC=x@example.com');

      expect(router.cc, isEmpty);
      expect(router.bcc.where((email) => email.isNotEmpty), isEmpty);
    });

    for (final link in [
      'mailto:alice@example.com%3Fsubject=Hello&body=Hi',
      'mailto:alice%40example.com%3Fsubject%3DHello%26body%3DHi',
      'https://mail.example.com/mailto?uri=mailto:alice@example.com%3Fsubject=Hello&body=Hi',
      'https://mail.example.com/mailto/?uri=${Uri.encodeComponent('mailto:alice@example.com%3Fsubject=Hello&body=Hi')}',
      'https://mail.example.com/mailto/?uri=${Uri.encodeComponent('mailto:alice@example.com?subject=Hello&body=Hi')}',
    ]) {
      test('SHOULD be read from an encoded query of $link', () {
        final router = open(link);

        expect(recipientOf(link), 'alice@example.com');
        expect(router.subject, 'Hello');
        expect(router.body, 'Hi');
      });
    }

    test('SHOULD be read from the encoded query of a link without address', () {
      final router = RouteUtils.generateNavigationRouterFromMailtoLink('mailto:%3Fsubject=Hello');

      expect(router.listEmailAddress?.map((recipient) => recipient.email), ['']);
      expect(router.subject, 'Hello');
    });

    test('SHOULD add no blank recipient for an empty uri of the browser handler', () {
      final router = RouteUtils.generateNavigationRouterFromMailtoLink(
        'https://mail.example.com/mailto/?uri=&to=alice@example.com');

      expect(router.listEmailAddress?.map((recipient) => recipient.email), ['alice@example.com']);
    });

    for (final link in ['https://mail.example.com/mailto?subject=Hello', 'https://mail.example.com/mailto/?uri=&subject=Hello']) {
      test('SHOULD add no blank recipient for $link, which holds no address', () {
        final router = RouteUtils.generateNavigationRouterFromMailtoLink(link);

        expect(router.listEmailAddress, isEmpty);
        expect(router.subject, 'Hello');
      });
    }

    test('SHOULD keep a repeated cc or bcc once', () {
      final router = open('mailto:alice@example.com?cc=x@example.com,x@example.com&bcc=y@example.com,y@example.com');

      expect(router.cc, ['x@example.com']);
      expect(router.bcc, ['y@example.com']);
    });

    test('SHOULD be read from a link that encodes its colon but not its @', () {
      const link = 'https://mail.example.com/mailto?uri=mailto%3Abob%2BMy%2520Folder@example.com%3Fsubject%3DHello';

      expect(recipientOf(link), 'bob+My%20Folder@example.com');
      expect(open(link).subject, 'Hello');
    });

    test('SHOULD be read after an address without scheme', () {
      const link = 'https://mail.example.com/mailto?uri=alice@example.com?subject=Hello&body=Hi';
      final router = open(link);

      expect(recipientOf(link), 'alice@example.com');
      expect(router.subject, 'Hello');
      expect(router.body, 'Hi');
    });

    test('SHOULD keep a list header address as written behind the browser handler', () {
      final router = RouteUtils.generateNavigationRouterFromMailtoLink(
        'https://mail.example.com/mailto?uri=mailto:leave+token%25@list.com?subject=x',
        source: MailtoLinkSource.listHeader,
      );

      expect(router.listEmailAddress?.single.email, 'leave+token%@list.com');
    });

    test('SHOULD keep cc and bcc given beside the uri of the browser handler', () {
      final router = open('https://mail.example.com/mailto/?uri=alice@example.com&cc=bob+a%2Bb@example.com&bcc=bob+x@example.com');

      expect(router.cc, ['bob+a%2Bb@example.com']);
      expect(router.bcc, ['bob+x@example.com']);
    });
  });
}
