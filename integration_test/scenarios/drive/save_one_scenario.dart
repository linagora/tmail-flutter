import 'save_to_drive_e2e_scenario.dart';

/// M1 happy path (H1) and the preference gate (U1).
class SaveOneScenario extends SaveToDriveE2eScenario {
  SaveOneScenario(super.$, super.robots);

  @override
  Future<void> execute() async {
    await setUpAccount();
    await _saveOne();
    await _preferenceOff();
  }

  Future<void> _saveOne() async {
    final attachment = await openCaseEmail('m1-h1');
    final drive = driveRobot;
    await drive.save(attachment);
    await drive.waitForSavedToast();
    await drive.waitForSaved(attachment);
    await waitForSavedKeyword();
    expectDriveFile(attachment, count: 1);
    await backToInbox();
  }

  Future<void> _preferenceOff() async {
    await openDrivePreference();
    await setDrivePreference(on: false);
    await robots.settingsRobot().closeSettingsFromDetail();
    final attachment = await openCaseEmail('m1-u1');
    await driveRobot.expectNoDriveChip(attachment);
    expectDriveFile(attachment, count: 0);
    await backToInbox();

    await openDrivePreference();
    await setDrivePreference(on: true);
    await robots.settingsRobot().closeSettingsFromDetail();

    // Turning it on offers Save at once, with no restart.
    final reopened = await reopenCaseEmail('m1-u1');
    await driveRobot.waitForSaveAction(reopened);
    await backToInbox();
  }
}
