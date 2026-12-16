import 'package:flutter_test/flutter_test.dart';

import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import 'save_to_drive_e2e_scenario.dart';

/// M2 happy paths: a saved attachment shows as saved after a new sign-in (H1),
/// and Save finds the file already in Drive when the keyword is lost (H2).
class SaveLookupScenario extends SaveToDriveE2eScenario {
  SaveLookupScenario(super.$, super.robots);

  final _gate = DriveFaultGate();

  @override
  Future<void> execute() async {
    await setUpAccount();
    await _gate.reset();
    await saveCase('m2-h1');
    await backToInbox();
    await saveCase('m2-h2');
    await removeSavedKeyword();
    await backToInbox();

    await signOutAndIn();
    await _lookupOnOpen();
    await _preSaveHit();
  }

  /// H1: the chip goes from checking to saved, and See in Drive shows the file.
  Future<void> _lookupOnOpen() async {
    final lookup = await _gate.add(DriveGateRules.lookupIntent({}));
    final attachment = await reopenCaseEmail('m2-h1');
    await driveRobot.waitForSaved(attachment);
    expect(await _gate.hits(lookup), greaterThanOrEqualTo(1), reason: 'Expected a LOOKUP on open');
    await driveRobot.openSeeInDrive(attachment);
    expectDriveFile(attachment, count: 1);
    await backToInbox();
  }

  /// H2: Drive already has the file, so Save uploads nothing and puts the keyword back.
  Future<void> _preSaveHit() async {
    await _gate.reset();
    final attachment = caseAttachment('m2-h2');
    final create = await _gate.add(DriveGateRules.fileCreate(attachment.name, {}));
    await reopenCaseEmail('m2-h2');
    await driveRobot.waitForSaveAction(attachment);
    await driveRobot.save(attachment);
    await driveRobot.waitForSaved(attachment);
    expect(await _gate.hits(create), 0, reason: 'Drive saw a second file create');
    await waitForSavedKeyword();
    expectDriveFile(attachment, count: 1);
    await backToInbox();
  }
}
