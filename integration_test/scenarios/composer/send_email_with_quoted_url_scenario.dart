import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:model/email/prefix_email_address.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/received_html_body.dart';
import '../../utils/send_and_wait_for_completion.dart';

/// The composer turns bare URLs into links when the mail is sent. A double
/// quote right after a URL must end the link: the rest stays plain text.
class SendEmailWithQuotedUrlScenario extends BaseTestScenario {
  const SendEmailWithQuotedUrlScenario(super.$, super.robots);

  static const _url = 'https://example.com/a';
  static const _tail = '"onmouseover="x" end';

  @override
  Future<void> runTestLogic() async {
    const email = String.fromEnvironment('BASIC_AUTH_EMAIL');
    if (email.isEmpty) throw StateError('BASIC_AUTH_EMAIL must not be empty');

    final subject =
        'Send email with quoted url ${DateTime.now().microsecondsSinceEpoch}';
    final threadRobot = robots.threadRobot();
    final composerRobot = robots.composerRobot();

    await robots.commonRobot().waitForMailboxReady();
    await threadRobot.openComposer();
    await composerRobot.expectComposerViewVisible();
    await composerRobot.grantContactPermission();
    // Commit the address with Done: the suggestion list may not show yet
    // when this is the first test on a fresh device.
    await composerRobot.recipient.enterRecipient(PrefixEmailAddress.to, email);
    await composerRobot.addSubject(subject);
    await composerRobot.addContent('see $_url$_tail');
    await composerRobot.waitForBodyContaining('example.com');
    await sendAndWaitForCompletion($, composerRobot);

    final html = await receivedHtmlBody(subject);
    final fragment = html_parser.parseFragment(html);
    final links = fragment
        .querySelectorAll('a')
        .where((a) => (a.attributes['href'] ?? '').contains('example.com'))
        .toList();
    expect(links, hasLength(1), reason: html);
    expect(links.single.attributes['href'], _url, reason: html);
    expect(links.single.text, _url, reason: html);
    expect(fragment.text, contains('$_url$_tail'), reason: html);
  }
}
