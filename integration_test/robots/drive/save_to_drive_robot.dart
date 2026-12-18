import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' show expect, isFalse;
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/attachment_item_widget.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/core_robot.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';

class DriveAttachment {
  const DriveAttachment(this.name);

  final String name;

  Selector get _chromeFile =>
      Selector(textContains: name, pkg: 'com.android.chrome');
}

class SaveToDriveRobot extends CoreRobot {
  SaveToDriveRobot(super.$);

  final _labels = AppLocalizations();

  PatrolFinder _chip(DriveAttachment attachment) =>
      $(LinagoraAttachmentChip).which<LinagoraAttachmentChip>(
        (widget) => widget.data.name == attachment.name,
      );

  PatrolFinder _driveAction(
    DriveAttachment attachment,
    Set<LinagoraAttachmentDriveState> states,
  ) => _chip(attachment).$(LinagoraAttachmentDriveAction).which<LinagoraAttachmentDriveAction>(
    (widget) => states.contains(widget.state),
  );

  PatrolFinder _action(PatrolFinder parent, String label) =>
      parent.$(Semantics).which<Semantics>((widget) => widget.properties.label == label);

  PatrolFinder get _savedToast => $(_labels.savedToTwakeDrive);

  Future<void> _tap(PatrolFinder finder) =>
      finder.tap(visibleTimeout: TestTimeouts.medium, settlePolicy: SettlePolicy.noSettle);

  Future<void> waitForSaveAction(DriveAttachment attachment) =>
      _action(_chip(attachment), _labels.saveToDrive).waitUntilExists(timeout: TestTimeouts.medium);

  Future<void> waitForSaved(DriveAttachment attachment) =>
      _driveAction(attachment, {LinagoraAttachmentDriveState.saved})
          .waitUntilExists(timeout: TestTimeouts.medium);

  Future<void> waitForChecking(DriveAttachment attachment) =>
      _driveAction(attachment, {LinagoraAttachmentDriveState.checking})
          .waitUntilExists(timeout: TestTimeouts.medium);

  /// A checking chip spins for as long as Drive is asked, so the tap must not wait for the screen to settle.
  Future<void> openListedEmailWithoutSettling(String subject) =>
      $(EmailTileBuilder)
          .which<EmailTileBuilder>((view) => view.presentationEmail.subject == subject)
          .tap(visibleTimeout: TestTimeouts.medium, settlePolicy: SettlePolicy.noSettle);

  Future<void> save(DriveAttachment attachment) =>
      _tap(_action(_chip(attachment), _labels.saveToDrive));

  /// A chip with a save in flight shows its Drive action but takes no taps.
  Future<void> expectBusyActionIgnoresTaps(DriveAttachment attachment) async {
    final action = _chip(attachment).$(LinagoraAttachmentDriveAction);
    await action.waitUntilExists(timeout: TestTimeouts.medium);
    expect($.tester.any(action.hitTestable()), isFalse, reason: 'Expected the busy action to ignore taps');
  }

  Future<void> waitForSavedToast() =>
      _savedToast.waitUntilVisible(timeout: TestTimeouts.medium);

  Future<void> waitForToast(String text) => $(text).waitUntilVisible(timeout: TestTimeouts.medium);

  /// The attachment's chip is on screen and offers no Save to Drive action.
  Future<void> expectNoSaveAction(DriveAttachment attachment) async {
    final chip = _chip(attachment);
    await chip.waitUntilExists(timeout: TestTimeouts.medium);
    await waitForCondition(() async {
      await $.pump();
      return !_action(chip, _labels.saveToDrive).exists;
    }, reason: 'Expected no Save to Drive action');
  }

  /// Without Save (preference off or upload unsupported) the attachment is a plain item, with no Drive chip.
  Future<void> expectNoDriveChip(DriveAttachment attachment) async {
    await $(AttachmentItemWidget)
        .which<AttachmentItemWidget>((widget) => widget.attachment.name == attachment.name)
        .waitUntilExists(timeout: TestTimeouts.medium);
    expect($.tester.any(_chip(attachment)), isFalse, reason: 'Expected no Drive chip');
  }

  /// Opens the saved file in Drive (Chrome) and comes back.
  Future<void> openSeeInDrive(DriveAttachment attachment) async {
    await _tap(_action(_chip(attachment), _labels.seeInDrive));
    await $.platform.mobile.waitUntilVisible(attachment._chromeFile, timeout: TestTimeouts.native);
    await $.platform.android.pressBack();
  }

  /// No toast with [text] shows for [within]: a late failure toast would still fail the test.
  Future<void> expectNoToast(String text, {Duration within = const Duration(seconds: 3)}) async {
    final end = DateTime.now().add(within);
    while (DateTime.now().isBefore(end)) {
      await $.pump(const Duration(milliseconds: 200));
      expect($(text).exists, isFalse, reason: 'Unexpected toast: $text');
    }
  }
}
