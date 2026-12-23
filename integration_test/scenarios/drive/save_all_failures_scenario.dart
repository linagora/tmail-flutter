import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../robots/drive/save_to_drive_robot.dart';
import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import 'save_to_drive_e2e_scenario.dart';

/// M4 unhappy paths. Each case has its own three-file email.
class SaveAllFailuresScenario extends SaveToDriveE2eScenario {
  SaveAllFailuresScenario(super.$, super.robots);

  static const _parts = ['a', 'b', 'c'];

  final _gate = DriveFaultGate();
  final _labels = AppLocalizations();

  @override
  Future<void> execute() async {
    await setUpAccount();
    await _oneFileFails();
    await _fullDriveEndsTheRun();
    await _leavingDuringTheRun();
    await _backgroundedFileIsNotConfirmed();
    await _deniedEndsTheRun();
  }

  Future<List<DriveAttachment>> _begin(String id) async {
    await _gate.reset();
    return openCaseEmailWith(id, _parts);
  }

  Future<void> _end() async {
    await backToInbox();
    await _gate.reset();
  }

  /// U1: one failed upload does not stop the files behind it.
  Future<void> _oneFileFails() async {
    final files = await _begin('m4-u1');
    final (a, b, c) = (files[0], files[1], files[2]);
    await _gate.add(DriveGateRules.fileCreate(b.name, {'status': 500, 'times': 1}));
    await driveRobot.saveAll();
    await driveRobot.waitForRunToast(runToast(saved: 2, notSaved: 1, cause: _labels.couldNotSaveTheAttachment));
    await driveRobot.waitForSaved(a);
    await driveRobot.waitForSaveAction(b);
    await driveRobot.waitForSaved(c);
    expectDriveFile(a, count: 1);
    expectDriveFile(b, count: 0);
    expectDriveFile(c, count: 1);
    await _end();
  }

  /// U2: a full Drive ends the run: the file behind the failed one is never sent.
  Future<void> _fullDriveEndsTheRun() async {
    final files = await _begin('m4-u2');
    final (a, b, c) = (files[0], files[1], files[2]);
    await _gate.add(DriveGateRules.fileCreate(b.name, {'status': 413}));
    final last = await _gate.add(DriveGateRules.fileCreate(c.name, {}));
    await driveRobot.saveAll();
    await driveRobot.waitForRunToast(runToast(saved: 1, notSaved: 2, cause: _labels.yourDriveIsFull));
    expect(await _gate.hits(last), 0, reason: 'Drive was asked for the file after a full Drive');
    await driveRobot.waitForSaved(a);
    await driveRobot.waitForSaveAction(b);
    await driveRobot.waitForSaveAction(c);
    expectDriveFile(a, count: 1);
    expectDriveFile(b, count: 0);
    expectDriveFile(c, count: 0);
    await _end();
  }

  /// U3: leaving the email cuts the run without a toast; reopening finds the cut file unsaved
  /// and a second Save all saves what is missing, one copy each.
  Future<void> _leavingDuringTheRun() async {
    final files = await _begin('m4-u3');
    final (a, b, c) = (files[0], files[1], files[2]);
    final held = await _gate.add(DriveGateRules.fileCreate(b.name, {'action': 'hold'}));
    await driveRobot.saveAll();
    await waitForCondition(() => _gate.isHeld(held), reason: 'Expected the file create to be held');
    await backToInbox();
    await _gate.release(held);
    await _gate.reset();
    await driveRobot.expectNoToasts([
      _labels.savedToTwakeDrive,
      runToast(saved: 1, notSaved: 1, notConfirmed: 1),
      runToast(saved: 1, notSaved: 1, notConfirmed: 1, cause: _labels.couldNotConfirmTheSave),
      runToast(saved: 2, notSaved: 1, cause: _labels.couldNotSaveTheAttachment),
    ], within: const Duration(seconds: 5));

    await driveRobot.openListedEmailWithoutSettling(caseSubject('m4-u3'));
    // The recovery LOOKUP for the cut file runs 15 s or more after the dispatch.
    await driveRobot.waitForSaveAction(b, timeout: TestTimeouts.long);
    await driveRobot.waitForSaveAction(c);
    await driveRobot.saveAll();
    await driveRobot.waitForRunToast(_labels.savedToTwakeDrive);
    for (final file in [a, b, c]) {
      await driveRobot.waitForSaved(file);
      expectDriveFile(file, count: 1);
    }
    await _end();
  }

  /// U4: Drive's answer to the file in flight arrives after the app left the foreground:
  /// the file may be stored, so it is not confirmed, and the run goes on once the app is back.
  Future<void> _backgroundedFileIsNotConfirmed() async {
    final files = await _begin('m4-u4');
    final (a, b, c) = (files[0], files[1], files[2]);
    final held = await _gate.add(DriveGateRules.fileCreate(b.name, {'action': 'hold', 'status': 500}));
    await driveRobot.saveAll();
    await waitForCondition(() => _gate.isHeld(held), reason: 'Expected the file create to be held');
    final nextUpload = await _gate.add(DriveGateRules.uploadIntent({}));
    await driveRobot.sendAppToBackground();
    await _gate.release(held);
    await Future<void>.delayed(const Duration(seconds: 5));
    expect(await _gate.hits(nextUpload), 0, reason: 'The next file started in the background');
    await driveRobot.bringAppBack();
    await driveRobot.waitForRunToast(runToast(saved: 2, notConfirmed: 1, cause: _labels.couldNotConfirmTheSave));
    expect(await _gate.hits(nextUpload), 1, reason: 'Expected the next file to start once the app is back');
    await driveRobot.waitForSaved(a);
    // The recovery LOOKUP for the cut file runs 15 s or more after the dispatch.
    await driveRobot.waitForSaveAction(b, timeout: TestTimeouts.long);
    await driveRobot.waitForSaved(c);
    expectDriveFile(a, count: 1);
    expectDriveFile(b, count: 0);
    expectDriveFile(c, count: 1);
    await _end();
  }

  /// U5: Drive refuses access twice: the run ends before any file is sent.
  Future<void> _deniedEndsTheRun() async {
    final files = await _begin('m4-u5');
    await _gate.add(DriveGateRules.uploadIntent({'status': 403, 'times': 2}));
    final waiting = [
      for (final file in files.skip(1)) await _gate.add(DriveGateRules.fileCreate(file.name, {})),
    ];
    await driveRobot.saveAll();
    await driveRobot.waitForRunToast(runToast(notSaved: 3, cause: _labels.driveAccessDenied));
    for (final rule in waiting) {
      expect(await _gate.hits(rule), 0, reason: 'Drive was asked for a file after access was denied');
    }
    for (final file in files) {
      await driveRobot.waitForSaveAction(file);
      expectDriveFile(file, count: 0);
    }
    await _end();
  }
}
