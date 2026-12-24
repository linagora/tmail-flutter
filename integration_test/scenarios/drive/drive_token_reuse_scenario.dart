import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import 'save_to_drive_e2e_scenario.dart';

/// One session costs one token exchange, a refused token one more, and so does a new sign-in.
class DriveTokenReuseScenario extends SaveToDriveE2eScenario {
  DriveTokenReuseScenario(super.$, super.robots);

  final _gate = DriveFaultGate();

  @override
  Future<void> execute() async {
    await setUpAccount();
    addTearDown(_gate.reset);
    await _gate.reset();
    final exchanges = await _gate.add(DriveGateRules.tokenExchange({}));

    await _save('token-1');
    await _save('token-2');
    expect(await _gate.hits(exchanges), 1, reason: 'Expected the second save to reuse the token');

    await _renewsOnceForTheWholeRun();
    expect(await _gate.hits(exchanges), 2, reason: 'Expected one renewal for the whole Save all run');

    await signOutAndIn();
    await _save('token-3');
    expect(await _gate.hits(exchanges), 3, reason: 'Expected the new session to exchange once');
  }

  /// Drive refuses the token on the first file of a Save all: the rest use the renewed one.
  Future<void> _renewsOnceForTheWholeRun() async {
    final savedToast = AppLocalizations().savedToTwakeDrive;
    await driveRobot.waitForToastGone(savedToast);
    final files = await openCaseEmailWith('token-all', ['a', 'b', 'c']);
    await _gate.add(DriveGateRules.uploadIntent({'status': 403, 'times': 1}));
    await driveRobot.saveAll();
    await driveRobot.waitForRunToast(savedToast);
    for (final file in files) {
      await driveRobot.waitForSaved(file);
      expectDriveFile(file, count: 1);
    }
    await backToInbox();
  }

  Future<void> _save(String caseId) async {
    expectDriveFile(await saveCase(caseId), count: 1);
    await backToInbox();
  }
}
