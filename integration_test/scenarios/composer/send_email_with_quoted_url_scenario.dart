import 'package:core/utils/platform_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_filter_condition.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_response.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/jmap_test_client.dart';
import '../../utils/send_and_wait_for_completion.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';

/// The composer turns bare URLs into links when the mail is sent. A double
/// quote right after a URL must end the link: the rest stays plain text.
class SendEmailWithQuotedUrlScenario extends BaseTestScenario {
  const SendEmailWithQuotedUrlScenario(super.$, super.robots);

  static const _subject = 'Send email with quoted url';
  static const _url = 'https://example.com/a';
  static const _tail = '"onmouseover="x" end';

  @override
  Future<void> runTestLogic() async {
    const email = String.fromEnvironment('BASIC_AUTH_EMAIL');
    if (email.isEmpty) throw StateError('BASIC_AUTH_EMAIL must not be empty');

    final threadRobot = robots.threadRobot();
    final composerRobot = robots.composerRobot();

    await robots.commonRobot().waitForMailboxReady();
    await threadRobot.openComposer();
    await composerRobot.expectComposerViewVisible();
    await composerRobot.grantContactPermission();
    // Commit the address with Done: the suggestion list may not show yet
    // when this is the first test on a fresh device.
    await composerRobot.recipient.enterRecipient(PrefixEmailAddress.to, email);
    await composerRobot.addSubject(_subject);
    await composerRobot.addContent('see $_url$_tail');
    await _waitForEditorBody(composerRobot.findComposerController());
    await sendAndWaitForCompletion($, composerRobot);

    final html = await _receivedHtmlBody();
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

  /// Send right after typing can race the editor sync and send an empty body.
  Future<void> _waitForEditorBody(ComposerController? controller) {
    return waitForCondition(
      () async {
        final body = PlatformInfo.isWeb
            ? controller?.textEditorWeb
            : await controller?.htmlEditorApi?.getText();
        return body?.contains('example.com') ?? false;
      },
      reason: 'typed body to reach the composer',
    );
  }

  /// The HTML body as stored on the server, i.e. exactly what was sent.
  Future<String> _receivedHtmlBody() async {
    final client = await JmapTestClient.current();
    final inboxId = await client.mailboxIdByRole(PresentationMailbox.roleInbox);
    String? html;
    await waitForCondition(
      () async {
        final query = await client.execute(
          QueryEmailMethod(client.accountId)
            ..addFilters(
              EmailFilterCondition(inMailbox: inboxId, subject: _subject),
            )
            ..addLimit(UnsignedInt(1)),
          QueryEmailResponse.deserialize,
        );
        if (query.ids.isEmpty) return false;
        final get = await client.execute(
          GetEmailMethod(client.accountId)
            ..addIds(query.ids.toSet())
            ..addProperties(Properties({'htmlBody', 'bodyValues'}))
            ..addFetchHTMLBodyValues(true),
          GetEmailResponse.deserialize,
        );
        final received = get.list.single;
        final partId = received.htmlBody?.first.partId;
        html = received.bodyValues?[partId]?.value;
        return html != null;
      },
      timeout: TestTimeouts.long,
      interval: const Duration(seconds: 1),
      reason: 'sent email to reach the inbox',
    );
    return html!;
  }
}
