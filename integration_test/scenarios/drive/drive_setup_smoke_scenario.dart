import 'save_to_drive_e2e_scenario.dart';

/// Proves the stack, the emulator, the OIDC login and the Save to Drive preference work.
class DriveSetupSmokeScenario extends SaveToDriveE2eScenario {
  DriveSetupSmokeScenario(super.$, super.robots);

  @override
  bool get savesToDrive => false;

  @override
  Future<void> execute() async {
    await setUpAccount();

    await openDrivePreference();
    await expectDrivePreference(on: true);
    await setDrivePreference(on: false);
    await robots.settingsRobot().closeSettingsFromDetail();

    await openDrivePreference();
    await expectDrivePreference(on: false);
  }
}
