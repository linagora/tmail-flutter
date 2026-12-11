import 'dart:convert';

import 'package:core/utils/html/html_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;

/// Where an outgoing autolink ends: `"`, backtick and `>` are never part of a
/// bare URL in text, so the link must stop there and the rest stays text.
void main() {
  List<({String href, String text})> linksOf(String html) => html_parser
      .parseFragment(html)
      .querySelectorAll('a')
      .map((a) => (href: a.attributes['href'] ?? '', text: a.text))
      .toList();

  String textOf(String html) => html_parser.parseFragment(html).text ?? '';

  group('HtmlUtils.wrapPlainTextLinks link boundary', () {
    final cases = <({String name, String input, String url})>[
      (
        name: 'raw double quotes after the URL stay plain text',
        input: '<p>see https://example.com/a"onmouseover="x"style="color:red end</p>',
        url: 'https://example.com/a',
      ),
      (
        name: 'an entity-encoded double quote ends the link',
        input: '<p>https://example.com/a&quot;b</p>',
        url: 'https://example.com/a',
      ),
      (
        name: 'a backtick ends the link',
        input: '<p>https://example.com/a`b</p>',
        url: 'https://example.com/a',
      ),
      (
        name: 'a URL in angle brackets does not take the closing ">"',
        input: '<p>Visit &lt;https://example.com&gt; now</p>',
        url: 'https://example.com',
      ),
      (
        name: 'a quoted reply keeps the link short',
        input:
            '<blockquote><p>'
            'https://example.com/a&quot;onmouseover=&quot;x&quot;'
            '</p></blockquote>',
        url: 'https://example.com/a',
      ),
      (
        name: 'a single quote inside the path stays part of the link',
        input: "<p>https://example.com/it's</p>",
        url: "https://example.com/it's",
      ),
      (
        name: 'a percent-encoded double quote stays part of the link',
        input: '<p>https://x.com/a%22b</p>',
        url: 'https://x.com/a%22b',
      ),
      (
        name: 'a double quote ends a mailto link',
        input: '<p>mailto:alice@example.com"foo</p>',
        url: 'mailto:alice@example.com',
      ),
      (
        name: 'a backtick ends an ftp link',
        input: '<p>ftp://files.example/a`b</p>',
        url: 'ftp://files.example/a',
      ),
      (
        name: 'a double quote ends a file link',
        input: '<p>file:///path/to/file"junk</p>',
        url: 'file:///path/to/file',
      ),
    ];

    for (final c in cases) {
      test(c.name, () {
        final result = HtmlUtils.wrapPlainTextLinks(c.input);

        expect(linksOf(result), [(href: c.url, text: c.url)]);
        expect(textOf(result), textOf(c.input));
      });
    }

    test('special characters never reach the href or change the text', () {
      const separators = ['"', "'", '<', '>', '`', '&', ' '];
      const tails = ['onmouseover="x"', 'b', '"x', "'x'", '>x<', '`x`'];
      const escape = HtmlEscape(HtmlEscapeMode.element);
      for (final sep in separators) {
        for (final tail in tails) {
          final text = 'go https://example.com/p$sep$tail end';
          final input = '<p>${escape.convert(text)}</p>';
          final result = HtmlUtils.wrapPlainTextLinks(input);

          expect(textOf(result), text, reason: input);
          for (final a
              in html_parser.parseFragment(result).querySelectorAll('a')) {
            expect(a.attributes.keys, ['href'], reason: input);
            expect(
              a.attributes['href'],
              isNot(contains(RegExp('["`<>]'))),
              reason: input,
            );
          }
        }
      }
    });
  });
}
