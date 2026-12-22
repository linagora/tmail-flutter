import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:model/email/prefix_email_address.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/received_html_body.dart';
import '../../utils/send_and_wait_for_completion.dart';

/// The composer turns bare URLs into links when the mail is sent. A URL whose
/// scheme is not lower case gets an href with only its scheme lower-cased, and
/// the link text stays as typed.
class SendEmailWithUpperCaseSchemeUrlScenario extends BaseTestScenario {
  const SendEmailWithUpperCaseSchemeUrlScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    const email = String.fromEnvironment('BASIC_AUTH_EMAIL');
    if (email.isEmpty) throw StateError('BASIC_AUTH_EMAIL must not be empty');

    final subject =
        'Send email with upper case scheme url ${DateTime.now().microsecondsSinceEpoch}';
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
    await composerRobot.addContent('see HTTPS://Example.com/Path and MAILTO:$email');
    await composerRobot.waitForBodyContaining('Example.com');
    await sendAndWaitForCompletion($, composerRobot);

    final html = await receivedHtmlBody(subject);
    final hrefByText = {
      for (final link in html_parser.parseFragment(html).querySelectorAll('a'))
        link.text: link.attributes['href'],
    };
    expect(
      hrefByText['HTTPS://Example.com/Path'],
      'https://Example.com/Path',
      reason: html,
    );
    expect(hrefByText['MAILTO:$email'], 'mailto:$email', reason: html);
  }
}
