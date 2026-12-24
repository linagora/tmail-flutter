import 'save_to_drive_e2e_scenario.dart';

/// Proves the stack, the emulator, the OIDC login and sign-out, and the Save to Drive preference work.
class DriveSetupSmokeScenario extends SaveToDriveE2eScenario {
  DriveSetupSmokeScenario(super.$, super.robots);

  @override
  bool get savesToDrive => false;

  @override
  bool get seedsSession => false;

  @override
  Future<void> execute() async {
    await setUpAccount();

    await openDrivePreference();
    await expectDrivePreference(on: true);
    await setDrivePreference(on: false);
    await robots.settingsRobot().closeSettingsFromDetail();

    await openDrivePreference();
    await expectDrivePreference(on: false);
    await robots.settingsRobot().closeSettingsFromDetail();

    // The other scenarios start seeded: only here are the logout prompt and the SSO re-login covered.
    await signOutAndIn();
  }
}
