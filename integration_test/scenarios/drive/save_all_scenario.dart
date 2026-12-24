import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../robots/drive/save_to_drive_robot.dart';
import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import 'save_to_drive_e2e_scenario.dart';

/// M4 happy paths: Save all with Stop and a resume, then Save all with Organize.
class SaveAllScenario extends SaveToDriveE2eScenario {
  SaveAllScenario(super.$, super.robots);

  static const _parts = ['a', 'b', 'c'];
  static const _target = DriveFolder.itOrganize;

  final _gate = DriveFaultGate();
  final _labels = AppLocalizations();

  @override
  Future<void> execute() async {
    await setUpAccount();
    await _stopsAndResumes();
    await _organizesTheWholeRun();
  }

  /// H1: Stop cuts the file in flight (not confirmed) and returns the waiting one (not saved); a second Save all saves what is left.
  Future<void> _stopsAndResumes() async {
    await _gate.reset();
    final files = await openCaseEmailWith('m4-h1', _parts);
    final (first, second, third) = (files[0], files[1], files[2]);
    await driveRobot.save(first);
    await driveRobot.waitForSaved(first);

    final held = await _gate.add(DriveGateRules.fileCreate(second.name, {'action': 'hold'}));
    await driveRobot.saveAll();
    await waitForCondition(() => _gate.isHeld(held), reason: 'Expected the file create to be held');
    await driveRobot.waitForProgress('0/2');
    await driveRobot.stopSaving();
    await _gate.release(held);
    // The cut file was already sent, so Drive may hold it: not confirmed. The waiting file never started.
    await driveRobot.waitForRunToast(runToast(notSaved: 1, notConfirmed: 1));
    // The recovery LOOKUP for the cut file runs 15 s or more after the dispatch.
    await driveRobot.waitForSaveAction(second, timeout: TestTimeouts.long);
    await driveRobot.waitForSaveAction(third);

    await _gate.reset();
    await driveRobot.saveAll();
    await driveRobot.waitForRunToast(_labels.savedToTwakeDrive);
    for (final file in files) {
      await driveRobot.waitForSaved(file);
      expectDriveFile(file, count: 1);
    }
    await driveRobot.waitForSaveAllHidden();
    await backToInbox();
  }

  /// H2: the run toast offers Organize once for the whole run: one MOVE takes all three files.
  Future<void> _organizesTheWholeRun() async {
    await _gate.reset();
    final move = await _gate.add(DriveGateRules.moveIntent({}));
    final files = await openCaseEmailWith('m4-h2', _parts);
    await driveRobot.waitForToastGone(_labels.savedToTwakeDrive);
    await driveRobot.saveAll();
    await driveRobot.waitForRunToast(_labels.savedToTwakeDrive);
    await driveRobot.tapOrganize();
    await driveRobot.pickDriveFolder(_target);
    await driveRobot.confirmMove();
    await driveRobot.waitForMovedToast(_target);
    expect(await _gate.hits(move), 1, reason: 'Expected one MOVE for the whole run');
    for (final file in files) {
      expectDriveFile(file, count: 1, folder: _target.path);
      expectDriveFile(file, count: 0);
    }
    await backToInbox();
  }
}
