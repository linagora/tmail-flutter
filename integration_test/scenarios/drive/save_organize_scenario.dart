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
    await _cancelKeepsTheFile();
    await _retriesAfterMoveFailure();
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

  /// U1: closing the picker moves nothing and shows no toast.
  Future<void> _cancelKeepsTheFile() async {
    final attachment = await _saveAndOrganize('m3-u1');
    await driveRobot.waitForMovePicker();
    await driveRobot.cancelMovePicker();
    await driveRobot.expectNoToast(_labels.movedToDrive);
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
}
