import 'package:flutter_test/flutter_test.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/top_bar_thread_selection.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';

class PermanentDeleteDialogCountWebScenario extends BaseTestScenario {
  const PermanentDeleteDialogCountWebScenario(super.$, super.robots);

  static const _firstSubject = 'delete count first';
  static const _secondSubject = 'delete count second';

  @override
  Future<void> runTestLogic() async {
    const email = String.fromEnvironment('BASIC_AUTH_EMAIL');
    final threadRobot = robots.threadRobot();
    final mailboxMenuRobot = robots.mailboxMenuRobot();
    final appLocalizations = AppLocalizations();

    await provisionEmail(
      [
        ProvisioningEmail(toEmail: email, subject: _firstSubject, content: ''),
        ProvisioningEmail(toEmail: email, subject: _secondSubject, content: ''),
      ],
      requestReadReceipt: false,
      refreshEmailView: false,
      folderLocationRole: PresentationMailbox.roleTrash,
    );
    await mailboxMenuRobot.navigation.openFolder(
      mailboxMenuRobot.mailboxItemByName(appLocalizations.trashMailboxDisplayName),
    );

    await threadRobot.selection.selectEmailWithSubject(_firstSubject);
    await _expectDialogThenCancel('permanently delete 1 item in Trash');

    await threadRobot.selection.selectEmailWithSubject(_secondSubject);
    await _expectDialogThenCancel('permanently delete 2 items in Trash');

    await expectViewVisible($(_firstSubject));
    await expectViewVisible($(_secondSubject));
  }

  /// Cancelling keeps the selection, so the next call adds to it.
  Future<void> _expectDialogThenCancel(String text) async {
    final appLocalizations = AppLocalizations();
    await $(TopBarThreadSelection)
        .$(find.byTooltip(appLocalizations.delete_permanently))
        .tap();

    await expectViewVisible($(find.textContaining(text, findRichText: true)));

    await $(appLocalizations.cancel).tap();
    await $.pumpAndSettle();
  }
}
