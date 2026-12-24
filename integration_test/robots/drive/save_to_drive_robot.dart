import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' show expect, isFalse;
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/attachment_item_widget.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';

import '../../base/core_robot.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';

class DriveAttachment {
  const DriveAttachment(this.name);

  final String name;

  Selector get _chromeFile =>
      Selector(textContains: name, pkg: 'com.android.chrome');
}

class DriveFolder {
  const DriveFolder(this.name, {required this.rowText});

  static const itOrganize = DriveFolder('IT Organize', rowText: 'IT Org');

  final String name;

  String get path => '/$name';

  /// Drive splits a folder name across TextViews ("IT Org" + "anize"): match the first part.
  final String rowText;

  Selector get _pickerRow => Selector(textContains: rowText);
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

  PatrolFinder get _saveAll => $(LinagoraSaveAllDriveButton);

  PatrolFinder get _savedToast => $(_labels.savedToTwakeDrive);

  Future<void> _tap(PatrolFinder finder) =>
      finder.tap(visibleTimeout: TestTimeouts.medium, settlePolicy: SettlePolicy.noSettle);

  Future<void> waitForSaveAction(
    DriveAttachment attachment, {
    Duration timeout = TestTimeouts.medium,
  }) => _action(_chip(attachment), _labels.saveToDrive).waitUntilExists(timeout: timeout);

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

  Future<void> saveAll() => _tap(_action(_saveAll, _labels.saveAllToDrive));

  Future<void> stopSaving() => _tap(_action(_saveAll, _labels.stopSaving));

  Future<void> waitForProgress(String doneOfTotal) =>
      _saveAll.$(doneOfTotal).waitUntilVisible(timeout: TestTimeouts.medium);

  Future<void> waitForSaveAllHidden() => waitForCondition(() async {
    await $.pump();
    return !_saveAll.exists;
  }, reason: 'Expected Save all to disappear');

  /// Returns once Flutter knows the app left the foreground: Home alone returns before the lifecycle
  /// change reaches Dart, and an answer that arrives in that gap would not count as arriving in the background.
  Future<void> sendAppToBackground() async {
    await $.platform.mobile.pressHome();
    await waitForCondition(() async {
      final state = WidgetsBinding.instance.lifecycleState;
      return state == AppLifecycleState.hidden || state == AppLifecycleState.paused;
    }, reason: 'Expected the app to leave the foreground');
  }

  Future<void> bringAppBack() => $.platform.mobile.openApp();

  Future<void> waitForSavedToast() =>
      _savedToast.waitUntilVisible(timeout: TestTimeouts.medium);

  Future<void> waitForToast(String text) => $(text).waitUntilVisible(timeout: TestTimeouts.medium);

  /// The toast that ends a Save all run: each file takes several seconds, so it comes after all of them.
  Future<void> waitForRunToast(String text) => $(text).waitUntilVisible(timeout: TestTimeouts.long);

  /// A toast left by an earlier case would pass for the one the next run shows.
  Future<void> waitForToastGone(String text) => waitForCondition(() async {
    await $.pump();
    return !$(text).exists;
  }, reason: 'Expected the toast to go: $text');

  /// The Organize pill rides the toast that ends a save run.
  Future<void> tapOrganize() => _tap($(_labels.organize));

  Future<void> tapRetry() => _tap($(_labels.retry));

  /// Drive's folder picker is a WebView: its confirm button is only reachable natively.
  Future<void> waitForMovePicker() =>
      $.platform.mobile.waitUntilVisible(Selector(text: _labels.saveTo), timeout: TestTimeouts.native);

  /// The picker opens in the saved file's folder (/Downloads/Mail): go up two levels
  /// to the Drive root, waiting for each level before the next tap.
  Future<void> pickDriveFolder(DriveFolder folder) async {
    final mobile = $.platform.mobile;
    final back = Selector(text: 'Back');
    await mobile.tap(back, timeout: TestTimeouts.native);
    await mobile.waitUntilVisible(Selector(text: 'Downloads'), timeout: TestTimeouts.native);
    await mobile.tap(back, timeout: TestTimeouts.native);
    await mobile.tap(folder._pickerRow, timeout: TestTimeouts.native);
  }

  Future<void> confirmMove() =>
      $.platform.mobile.tap(Selector(text: _labels.saveTo), timeout: TestTimeouts.native);

  Future<void> cancelMovePicker() => $.platform.android.pressBack();

  /// The picker is gone, so the exit that closed it was taken.
  Future<void> waitForMovePickerClosed() => waitForCondition(() async {
    await $.pump();
    return !$(DriveIntentWebViewModal).exists;
  }, reason: 'Expected the Drive picker to close');

  /// Drive's own Cancel on the MOVE page, an exit Drive draws itself (no host Close after `ready`).
  Future<void> tapDriveCancel() =>
      $.platform.mobile.tap(Selector(text: 'Cancel'), timeout: TestTimeouts.native);

  /// Drive returns each moved file with its path, so the toast names the folder.
  Future<void> waitForMovedToast(DriveFolder folder) =>
      $(_labels.movedTo(folder.path)).waitUntilVisible(timeout: TestTimeouts.medium);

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
  Future<void> expectNoToast(String text, {Duration within = const Duration(seconds: 3)}) =>
      expectNoToasts([text], within: within);

  /// None of [texts] shows during the same [within].
  Future<void> expectNoToasts(List<String> texts, {Duration within = const Duration(seconds: 3)}) async {
    final end = DateTime.now().add(within);
    while (DateTime.now().isBefore(end)) {
      await $.pump(const Duration(milliseconds: 200));
      for (final text in texts) {
        expect($(text).exists, isFalse, reason: 'Unexpected toast: $text');
      }
    }
  }
}
