import 'package:flutter_test/flutter_test.dart';

import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import 'save_to_drive_e2e_scenario.dart';

/// One session costs one token exchange; a new sign-in costs one more.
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

    await signOutAndIn();
    await _save('token-3');
    expect(await _gate.hits(exchanges), 2, reason: 'Expected the new session to exchange once');
  }

  Future<void> _save(String caseId) async {
    expectDriveFile(await saveCase(caseId), count: 1);
    await backToInbox();
  }
}
