import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import 'save_to_drive_e2e_scenario.dart';

/// M2 unhappy paths U1..U4: the file is gone, LOOKUP fails, the upload outcome is unknown.
class SaveLookupFailuresScenario extends SaveToDriveE2eScenario {
  SaveLookupFailuresScenario(super.$, super.robots);

  final _gate = DriveFaultGate();
  final _labels = AppLocalizations();

  @override
  Future<void> execute() async {
    await setUpAccount();
    await _gate.reset();
    final trashed = await saveCase('m2-u1');
    await backToInbox();
    await saveCase('m2-u2');
    await backToInbox();
    await _gate.deleteDriveFile(trashed.name);

    await signOutAndIn();
    await _fileTrashed();
    await _lookupFails();
    await _preSaveLookupFails();
    await _recoveryMiss();
  }

  Future<void> _end() async {
    await backToInbox();
    await _gate.reset();
  }

  /// U1: the file was trashed in Drive, so the chip offers Save again, with no toast.
  Future<void> _fileTrashed() async {
    final lookup = await _gate.add(DriveGateRules.lookupIntent({}));
    final attachment = await reopenCaseEmail('m2-u1');
    await waitForCondition(
      () async => await _gate.hits(lookup) >= 1,
      reason: 'Expected a LOOKUP on open',
    );
    await driveRobot.waitForSaveAction(attachment);
    await driveRobot.expectNoToast(_labels.couldNotReachDrive);
    expectDriveFile(attachment, count: 0);
    await _end();
  }

  /// U2: the LOOKUP on open fails; the chip stays quiet and the saved file stays in Drive.
  Future<void> _lookupFails() async {
    final lookup = await _gate.add(DriveGateRules.lookupIntent({'status': 500}));
    final attachment = await reopenCaseEmail('m2-u2');
    await waitForCondition(
      () async => await _gate.hits(lookup) >= 1,
      reason: 'Expected a LOOKUP on open',
    );
    await driveRobot.waitForSaveAction(attachment);
    await driveRobot.expectNoToast(_labels.couldNotReachDrive);
    expect(await _gate.hits(lookup), 1, reason: 'Expected no LOOKUP retry');
    expectDriveFile(attachment, count: 1);
    await _end();
  }

  /// U3: the pre-save LOOKUP fails, the upload still runs once.
  Future<void> _preSaveLookupFails() async {
    final lookup = await _gate.add(DriveGateRules.lookupIntent({'status': 500}));
    final attachment = await openCaseEmail('m2-u3');
    final create = await _gate.add(DriveGateRules.fileCreate(attachment.name, {}));
    final lookupsBeforeSave = await _gate.hits(lookup);
    await driveRobot.save(attachment);
    await driveRobot.waitForSaved(attachment);
    expect(await _gate.hits(lookup), greaterThan(lookupsBeforeSave), reason: 'Expected the pre-save LOOKUP');
    expect(await _gate.hits(create), 1, reason: 'Expected exactly one file create');
    expectDriveFile(attachment, count: 1);
    await _end();
  }

  /// U4: the user leaves while the create is held and Drive refuses it; reopening shows checking while it
  /// asks Drive, finds nothing and the next Save uploads one copy.
  Future<void> _recoveryMiss() async {
    final attachment = await openCaseEmail('m2-u4');
    final held = await _gate.add(DriveGateRules.fileCreate(attachment.name, {'action': 'hold'}));
    await driveRobot.save(attachment);
    await waitForCondition(() => _gate.isHeld(held), reason: 'Expected the file create to be held');
    await backToInbox();
    await _gate.release(held);
    // The released rule would hold the next create too.
    await _gate.reset();

    // Checking shows from the reopen until the recovery LOOKUP ends (the app's 10 s HTTP timeout drops a held one):
    // open without settling, a settling tap waits for the spinner to stop, and look for it first.
    final lookup = await _gate.add(
      DriveGateRules.lookupIntent({'action': 'hold', 'release': 'forward', 'times': 1}),
    );
    await driveRobot.openListedEmailWithoutSettling(caseSubject('m2-u4'));
    await driveRobot.waitForChecking(attachment);
    // The recovery LOOKUP runs 15 s or more after the dispatch.
    await waitForCondition(
      () => _gate.isHeld(lookup),
      timeout: TestTimeouts.long,
      reason: 'Expected a recovery LOOKUP',
    );
    await _gate.release(lookup);
    await driveRobot.waitForSaveAction(attachment);
    await driveRobot.save(attachment);
    await driveRobot.waitForSaved(attachment);
    expectDriveFile(attachment, count: 1);
    await _end();
  }
}
