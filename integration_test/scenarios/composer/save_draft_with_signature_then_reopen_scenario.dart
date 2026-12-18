import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_identity.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import 'save_draft_by_closing_composer_mixin.dart';

class SaveDraftWithSignatureThenReopenScenario extends BaseTestScenario
    with SaveDraftByClosingComposerMixin {
  const SaveDraftWithSignatureThenReopenScenario(super.$, super.robots);

  static const _signatureMarker = 'DRAFT_SIGNATURE_MARKER';

  static const _email = String.fromEnvironment('BASIC_AUTH_EMAIL');

  @override
  Future<void> prepare() async {
    await super.prepare();
    if (_email.isEmpty) throw StateError('BASIC_AUTH_EMAIL must not be empty');
    // Before the app mounts, so the first identity load already holds these identities.
    await provisionIdentities([
      ProvisioningIdentity(
        identity: Identity(
          name: 'Draft Signature Identity',
          email: _email,
          htmlSignature: Signature(_signatureMarker),
          sortOrder: UnsignedInt(0),
        ),
        isDefault: true,
      ),
    ]);
  }

  @override
  Future<void> runTestLogic() async {
    const email = String.fromEnvironment('BASIC_AUTH_EMAIL');

    final subject =
        'Draft with signature ${DateTime.now().microsecondsSinceEpoch}';
    final composerRobot = robots.composerRobot();
    final signatureRobot = composerRobot.signature!;
    final threadRobot = robots.threadRobot();
    final mailboxMenuRobot = robots.mailboxMenuRobot();
    final l10n = AppLocalizations();

    await robots.commonRobot().waitForMailboxReady();

    await threadRobot.openComposer();
    await composerRobot.expectComposerViewVisible();
    await composerRobot.grantContactPermission();
    // Wait for the identity marker before other edits. Do not call addContent
    // via web enterText here: it replaces note-editable and wipes the signature.
    await signatureRobot.waitForSignatureMarker(_signatureMarker);
    await composerRobot.addRecipient(PrefixEmailAddress.to, email);
    await composerRobot.addSubject(subject);
    // Confirm the signature survived recipient/subject edits before saving.
    await signatureRobot.waitForSignatureMarker(_signatureMarker);

    await saveDraftByClosingComposer(composerRobot, l10n);

    await mailboxMenuRobot.navigation.openFolder(
      mailboxMenuRobot.mailboxItemByName(l10n.draftsMailboxDisplayName),
    );
    await waitForCondition(
      () => $(subject).exists,
      timeout: TestTimeouts.long,
      reason: 'saved draft $subject to appear in Drafts',
    );
    await threadRobot.openEmailWithSubject(subject);
    await composerRobot.expectComposerViewVisible();
    // Assertion robot owns the reopen visibility wait + expects (not a second
    // identical waitForSignatureMarker that would make the expects vacuous).
    await signatureRobot.expectSingleVisibleSignature(_signatureMarker);

    // Reopening is not an edit: closing now must not ask to save again.
    await composerRobot.expectComposerClosedWithoutSavePrompt();
  }
}
