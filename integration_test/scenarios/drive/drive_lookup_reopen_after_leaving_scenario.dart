import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';

import '../../utils/drive_fault_gate.dart';
import '../../utils/drive_gate_rules.dart';
import '../../utils/wait_for_condition.dart';
import 'save_to_drive_e2e_scenario.dart';

/// Leaving an email while its LOOKUP is in flight must not stop a reopen from asking Drive again.
class DriveLookupReopenAfterLeavingScenario extends SaveToDriveE2eScenario {
  DriveLookupReopenAfterLeavingScenario(super.$, super.robots);

  final _gate = DriveFaultGate();

  @override
  Future<void> execute() async {
    await setUpAccount();
    final attachment = await openCaseEmail('m2-c4');
    await driveRobot.save(attachment);
    await driveRobot.waitForSavedToast();
    await waitForSavedKeyword();
    await backToInbox();
    // The save writes the keyword on the server only: refresh so the list email carries it.
    await _refreshList();

    addTearDown(_gate.reset);
    await _gate.reset();
    final lookup = await _gate.add(DriveGateRules.lookupIntent({'action': 'hold', 'times': 1}));

    await _reopen();
    await waitForCondition(() => _gate.isHeld(lookup), reason: 'Expected the first open to send a LOOKUP');
    await backToInbox();

    await Future<void>.delayed(const Duration(seconds: 3));
    await _reopen();
    await waitForCondition(
      () async => await _gate.hits(lookup) >= 2,
      timeout: const Duration(seconds: 45),
      reason: 'Expected the reopen to send a new LOOKUP',
    );
    await driveRobot.waitForSaved(attachment);
    await backToInbox();
  }

  String get _subject => 'Drive IT m2-c4 $runId';

  /// Flings the email tile itself: the subject text also appears outside the list.
  Future<void> _refreshList() async {
    final tile = $(EmailTileBuilder).which<EmailTileBuilder>((view) => view.presentationEmail.subject == _subject);
    await tile.waitUntilVisible();
    await $.tester.fling(tile, const Offset(0, 300), 1000);
    await $.pumpAndSettle();
  }

  Future<void> _reopen() => robots.threadRobot().openEmailWithSubject(_subject);
}
