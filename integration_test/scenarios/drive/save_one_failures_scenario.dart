import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../robots/drive/save_to_drive_robot.dart';
import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import '../../utils/wait_for_condition.dart';
import 'save_to_drive_e2e_scenario.dart';

/// M1 unhappy paths U2..U9. Each case has its own email; U9 runs last because it
/// makes Drive unavailable for the rest of the session.
class SaveOneFailuresScenario extends SaveToDriveE2eScenario {
  SaveOneFailuresScenario(super.$, super.robots);

  final _gate = DriveFaultGate();
  final _labels = AppLocalizations();

  @override
  Future<void> execute() async {
    await setUpAccount();
    await _busyChipOffersNoSave();
    await _failsWith('m1-u3', (file) => DriveGateRules.fileCreate(file, {'status': 413}), _labels.yourDriveIsFull);
    await _retryAfterUploadFailure();
    await _savesAfterIntentStatus('m1-u5', times: 1);
    await _failsWith('m1-u6', (_) => DriveGateRules.uploadIntent({'status': 403, 'times': 2}), _labels.driveAccessDenied);
    await _failsWith('m1-u7', (_) => DriveGateRules.uploadIntent({'status': 500}), _labels.couldNotReachDrive);
    await _failsWith('m1-u8', (_) => DriveGateRules.blobUrlMint({'status': 500}), _labels.couldNotGetTheAttachment);
    await _uploadUnsupported();
  }

  Future<(DriveAttachment, DriveFaultRule)> _begin(
    String id,
    Map<String, Object?> Function(String file) rule,
  ) async {
    await _gate.reset();
    final attachment = await openCaseEmail(id);
    return (attachment, await _gate.add(rule(attachment.name)));
  }

  Future<void> _end() async {
    await backToInbox();
    await _gate.reset();
  }

  Future<void> _failsWith(
    String id,
    Map<String, Object?> Function(String file) rule,
    String toast,
  ) async {
    final (attachment, _) = await _begin(id, rule);
    await driveRobot.save(attachment);
    await driveRobot.waitForToast(toast);
    await driveRobot.waitForSaveAction(attachment);
    expectDriveFile(attachment.name, count: 0);
    await _end();
  }

  /// U2: while the create is held the chip offers no Save and its busy action ignores taps, so Drive sees one file create.
  Future<void> _busyChipOffersNoSave() async {
    final (attachment, held) = await _begin(
      'm1-u2',
      (file) => DriveGateRules.fileCreate(file, {'action': 'hold', 'release': 'forward'}),
    );
    await driveRobot.save(attachment);
    await waitForCondition(() => _gate.isHeld(held), reason: 'Expected the file create to be held');
    await driveRobot.expectNoSaveAction(attachment);
    await driveRobot.expectBusyActionIgnoresTaps(attachment);
    await _gate.release(held);
    await driveRobot.waitForSaved(attachment);
    expect(await _gate.hits(held), 1, reason: 'Drive saw more than one file create');
    expectDriveFile(attachment.name, count: 1);
    await _end();
  }

  /// U4: the first upload fails, the second tap saves.
  Future<void> _retryAfterUploadFailure() async {
    final (attachment, _) = await _begin(
      'm1-u4',
      (file) => DriveGateRules.fileCreate(file, {'status': 500, 'times': 1}),
    );
    await driveRobot.save(attachment);
    await driveRobot.waitForToast(_labels.couldNotSaveTheAttachment);
    await driveRobot.waitForSaveAction(attachment);
    await driveRobot.save(attachment);
    await driveRobot.waitForSaved(attachment);
    expectDriveFile(attachment.name, count: 1);
    await _end();
  }

  /// U5: one 403 renews the access and the save goes through.
  Future<void> _savesAfterIntentStatus(String id, {required int times}) async {
    final (attachment, _) = await _begin(
      id,
      (_) => DriveGateRules.uploadIntent({'status': 403, 'times': times}),
    );
    await driveRobot.save(attachment);
    await driveRobot.waitForSaved(attachment);
    expectDriveFile(attachment.name, count: 1);
    await _end();
  }

  /// U9: a Workplace without a Drive service ends Save for the session.
  Future<void> _uploadUnsupported() async {
    final (attachment, _) = await _begin(
      'm1-u9',
      (_) => DriveGateRules.uploadIntent({'action': 'rewrite', 'rewrite': {'services': <Object>[]}}),
    );
    await driveRobot.save(attachment);
    await driveRobot.waitForToast(_labels.saveToDriveNotAvailable);
    await driveRobot.expectNoSaveAction(attachment);
    expectDriveFile(attachment.name, count: 0);
    await _end();
  }
}
