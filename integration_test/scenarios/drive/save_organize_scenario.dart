import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../robots/drive/save_to_drive_robot.dart';
import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import 'save_to_drive_e2e_scenario.dart';

/// M3: Organize moves the saved file through Drive's folder picker (MOVE).
/// The Organize pill is short-lived, so each case taps it before anything else.
class SaveOrganizeScenario extends SaveToDriveE2eScenario {
  SaveOrganizeScenario(super.$, super.robots);

  static const _target = DriveFolder('IT Organize', rowText: 'IT Org');

  final _gate = DriveFaultGate();
  final _labels = AppLocalizations();

  @override
  Future<void> execute() async {
    await setUpAccount();
    await _organizes();
    await _cancelKeepsTheFile('m3-u1', driveRobot.cancelMovePicker);
    await _cancelKeepsTheFile('m3-u3', driveRobot.tapDriveCancel);
    await _retriesAfterMoveFailure();
    await _reopenFindsMovedFile();
  }

  /// Saves the case's attachment and returns while the Organize pill is still shown.
  Future<DriveAttachment> _saveAndOrganize(String id, {Map<String, Object?>? gateRule}) async {
    await _gate.reset();
    if (gateRule != null) await _gate.add(gateRule);
    final attachment = await openCaseEmail(id);
    await driveRobot.save(attachment);
    await driveRobot.tapOrganize();
    return attachment;
  }

  Future<void> _movePicked(DriveAttachment attachment) async {
    await driveRobot.pickDriveFolder(_target);
    await driveRobot.confirmMove();
    await driveRobot.waitForMovedToast(_target);
    expectDriveFile(attachment, count: 1, folder: _target.path);
    expectDriveFile(attachment, count: 0);
    await backToInbox();
  }

  /// H1: Organize, pick the folder, confirm. Drive holds the file there and no longer in /Downloads/Mail.
  Future<void> _organizes() async {
    final attachment = await _saveAndOrganize('m3-h1');
    await _movePicked(attachment);
  }

  /// U1 (Android Back) and U3 (Drive's Cancel): closing the picker moves nothing and shows no toast.
  Future<void> _cancelKeepsTheFile(String id, Future<void> Function() closePicker) async {
    final attachment = await _saveAndOrganize(id);
    await driveRobot.waitForMovePicker();
    await closePicker();
    await driveRobot.waitForMovePickerClosed();
    await driveRobot.expectNoToasts([
      _labels.movedToDrive,
      _labels.movedTo('/Downloads/Mail'),
      _labels.movedTo(_target.path),
      _labels.couldNotOpenOrganize,
    ]);
    await driveRobot.waitForSaved(attachment);
    expectDriveFile(attachment, count: 1);
    await backToInbox();
  }

  /// U2: Drive refuses the first MOVE, the toast offers Retry, and the retry moves the file.
  Future<void> _retriesAfterMoveFailure() async {
    final attachment = await _saveAndOrganize(
      'm3-u2',
      gateRule: DriveGateRules.moveIntent({'status': 500, 'times': 1}),
    );
    await driveRobot.waitForToast(_labels.couldNotOpenOrganize);
    await driveRobot.tapRetry();
    await _movePicked(attachment);
  }

  /// H2: after a new sign-in, LOOKUP still finds the file H1 moved, so the chip shows saved
  /// and offers no Save that would put a second copy in /Downloads/Mail.
  /// Signing out drops the stored results: a fresh LOOKUP time would skip the LOOKUP on open.
  Future<void> _reopenFindsMovedFile() async {
    await signOutAndIn();
    await _gate.reset();
    final lookup = await _gate.add(DriveGateRules.lookupIntent({}));
    final attachment = await reopenCaseEmail('m3-h1');
    await driveRobot.waitForSaved(attachment);
    expect(await _gate.hits(lookup), greaterThanOrEqualTo(1), reason: 'Expected a LOOKUP on open');
    await driveRobot.expectNoSaveAction(attachment);
    await backToInbox();
  }
}
