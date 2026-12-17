import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_view.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/from_composer_mobile_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_identity.dart';
import '../../robots/composer_robot.dart';
import '../../robots/identities_list_menu_robot.dart';
import '../../robots/mailbox_menu_robot.dart';
import '../../robots/thread_robot.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';

class ChangeIdentityInDraftEmailScenario extends BaseTestScenario {
  const ChangeIdentityInDraftEmailScenario(super.$, super.robots);

  static const _email = String.fromEnvironment('BASIC_AUTH_EMAIL');
  static final _identity1 = Identity(
    name: 'Identity 1',
    email: _email,
    htmlSignature: Signature('Signature 1'),
    sortOrder: UnsignedInt(0),
  );
  static final _identity2 = Identity(
    name: 'Identity 2',
    email: _email,
    htmlSignature: Signature('Signature 2'),
    sortOrder: UnsignedInt(100),
  );

  @override
  Future<void> prepare() async {
    await super.prepare();
    if (_email.isEmpty) throw StateError('BASIC_AUTH_EMAIL must not be empty');
    // Before the app mounts, so the first identity load already holds these identities.
    await provisionIdentities([
      ProvisioningIdentity(identity: _identity1, isDefault: true),
      ProvisioningIdentity(identity: _identity2),
    ]);
  }

  @override
  Future<void> runTestLogic() async {
    const subject ='Change identity in draft email';

    final threadRobot = ThreadRobot($);
    final composerRobot = ComposerRobot($);
    final mailboxMenuRobot = MailboxMenuRobot($);
    final identitiesListMenuRobot = IdentitiesListMenuRobot($);
    final imagePaths = ImagePaths();
    final appLocalizations = AppLocalizations();

    await $.pumpAndSettle();

    await threadRobot.openComposer();
    await $.pumpAndSettle();
    await _expectComposerViewVisible();

    await composerRobot.grantContactPermission();

    await composerRobot.addSubject(subject);
    await composerRobot.addContent(subject);

    await composerRobot.tapToRecipientExpandButton();
    await $.pumpAndSettle();
    await _expectIdentityVisible(_identity1);

    await composerRobot.tapFromFieldPopupMenu();
    await identitiesListMenuRobot.selectIdentityByName(_identity2.name!);
    await $.pumpAndSettle();
    await _expectIdentityVisible(_identity2);

    await composerRobot.tapMoreOptionOnAppBar();
    await _expectSaveAsDraftOptionPopupMenuVisible();

    await composerRobot.tapSaveAsDraftPopupItemOnMenu();
    // The "saving to drafts" modal (barrierDismissible:false / canPop:false) covers
    // the close button until the save commits, so tapCloseComposer naturally blocks
    // until the button is hit-testable again — no extra wait needed. The draft's
    // existence is asserted durably below by reopening it from the Drafts folder.
    await composerRobot.tapCloseComposer(imagePaths);

    await threadRobot.openMailbox();
    await mailboxMenuRobot
        .navigation.openFolder(mailboxMenuRobot.mailboxItemByName(appLocalizations.draftsMailboxDisplayName));

    await threadRobot.openEmailWithSubject(subject);
    await _expectComposerViewVisible();

    await composerRobot.grantContactPermission();

    await composerRobot.tapToRecipientExpandButton();
    await $.pumpAndSettle();
    await _expectIdentityVisible(_identity2);
  }

  Future<void> _expectComposerViewVisible() =>
      expectViewVisible($(ComposerView));

  Future<void> _expectSaveAsDraftOptionPopupMenuVisible() =>
      expectViewVisible($(#save_as_draft_popup_item));

  Future<void> _expectIdentityVisible(Identity identity) async {
    await waitForCondition(
      () => $(FromComposerMobileWidget)
          .which<FromComposerMobileWidget>(
              (widget) => widget.selectedIdentity?.name == identity.name)
          .visible,
      timeout: TestTimeouts.medium,
    );
  }
}
