import 'package:flutter_test/flutter_test.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/jmap_sent_email_reader.dart';
import 'restricted_distribution_composer_mixin.dart';

/// A saved reply to a restricted email stores what it answers and is still locked once reopened.
class ReopenDraftReplyToRestrictedEmailScenario extends BaseTestScenario
    with RestrictedDistributionComposerMixin {
  const ReopenDraftReplyToRestrictedEmailScenario(super.$, super.robots);

  static const _subject = 'Draft within the company';
  static const _draftSubject = 'Re: $_subject';
  static const _draftBody = 'Notes for the team only.';

  @override
  Future<void> prepare() async {
    await super.prepare();
    await enableRestrictedDistribution();
  }

  @override
  Future<void> runTestLogic() async {
    final composerRobot = robots.composerRobot();
    await openReplyToRestrictedEmail(_subject);
    await composerRobot.restrictedDistribution.expectRestrictionRequired();
    await composerRobot.addContent(_draftBody);
    // The editor reports its content asynchronously, and the draft is saved from what it reported.
    await composerRobot.waitForBodyContaining(_draftBody);

    await composerRobot.tapSaveAsDraftButton();
    await _expectStoredDraft();
    await composerRobot.expectComposerClosedWithoutSavePrompt();

    await _openDraft();
    await composerRobot.restrictedDistribution.expectRestrictionRequired();
    await composerRobot.restrictedDistribution.expectOptionLocked();
  }

  Future<void> _expectStoredDraft() async {
    final draft = await const JmapSentEmailReader().readFrom(PresentationMailbox.roleDrafts, _draftSubject);
    await expectStoredCopyRestricted(draft);
    expect(
      draft.headers?.any((header) => header.name.toLowerCase() == EmailAnswering.headerName.toLowerCase()),
      isTrue,
      reason: 'the header naming the answered email',
    );
  }

  Future<void> _openDraft() async {
    final mailboxMenuRobot = robots.mailboxMenuRobot();
    await robots.emailRobot().onTapBackButton();
    await robots.threadRobot().openMailbox();
    await mailboxMenuRobot.navigation.openFolder(
      mailboxMenuRobot.mailboxItemByName(AppLocalizations().draftsMailboxDisplayName),
    );
    await robots.threadRobot().openEmailWithSubject(_draftSubject);
    await robots.composerRobot().expectComposerViewVisible();
    // The answered email is read back only once the draft content is in, so the lock is judged after that.
    await robots.composerRobot().waitForBodyContaining(_draftBody);
  }
}
