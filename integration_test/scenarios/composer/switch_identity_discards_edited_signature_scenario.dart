import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_identity.dart';

class SwitchIdentityDiscardsEditedSignatureScenario extends BaseTestScenario {
  const SwitchIdentityDiscardsEditedSignatureScenario(super.$, super.robots);

  static const _firstMarker = 'SIG_ONE_MARKER';
  static const _secondMarker = 'SIG_TWO_MARKER';
  static const _editedText = 'EDITED_BY_USER';
  static const _secondIdentityName = 'Identity 2';
  static const _noSignatureIdentityName = 'Identity Without Signature';

  static const _email = String.fromEnvironment('BASIC_AUTH_EMAIL');

  @override
  Future<void> prepare() async {
    await super.prepare();
    if (_email.isEmpty) throw StateError('BASIC_AUTH_EMAIL must not be empty');
    // Before the app mounts, so the first identity load already holds these identities.
    await provisionIdentities([
      ProvisioningIdentity(
        identity: Identity(
          name: 'Identity 1',
          email: _email,
          htmlSignature: Signature(_firstMarker),
          sortOrder: UnsignedInt(0),
        ),
        isDefault: true,
      ),
      ProvisioningIdentity(
        identity: Identity(
          name: _secondIdentityName,
          email: _email,
          htmlSignature: Signature(_secondMarker),
          sortOrder: UnsignedInt(100),
        ),
      ),
      ProvisioningIdentity(
        identity: Identity(
          name: _noSignatureIdentityName,
          email: _email,
          sortOrder: UnsignedInt(200),
        ),
      ),
    ]);
  }

  @override
  Future<void> runTestLogic() async {

    final composerRobot = robots.composerRobot();
    final signatureRobot = composerRobot.signature!;

    await robots.commonRobot().waitForMailboxReady();

    await robots.threadRobot().openComposer();
    await composerRobot.expectComposerViewVisible();
    await composerRobot.grantContactPermission();
    await signatureRobot.waitForSignatureMarker(_firstMarker);

    await signatureRobot.editSignature(_firstMarker, _editedText);

    // No new signature is inserted here, so nothing overwrites a leftover part
    // or refreshes the cached body: only the removal itself can drop them.
    await signatureRobot.switchIdentity(_noSignatureIdentityName);
    await signatureRobot.expectNoSignature(
      absentText: [_firstMarker, _editedText],
    );

    await signatureRobot.switchIdentity(_secondIdentityName);
    await signatureRobot.expectOnlySignature(
      _secondMarker,
      absentText: [_firstMarker, _editedText],
    );
  }
}
