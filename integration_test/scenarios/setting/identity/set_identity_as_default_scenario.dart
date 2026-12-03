import 'package:core/presentation/resources/image_paths.dart';

import '../../../base/base_test_scenario.dart';
import '../../../robots/profiles_robot.dart';
import 'create_new_identity_scenario.dart';

class SetIdentityAsDefaultScenario extends BaseTestScenario {
  const SetIdentityAsDefaultScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    final profilesRobot = ProfilesRobot($);
    final imagePaths = ImagePaths();
    final createNewIdentityScenario = CreateNewIdentityScenario(
      $,
      robots,
      identityNames: ['Default Identity 1', 'Default Identity 2'],
    );
    await createNewIdentityScenario.runTestLogic();
    await $.pumpAndTrySettle();

    await profilesRobot.selectIdentityAsDefault(
      'Default Identity 1',
      imagePaths,
    );
    await $.pumpAndTrySettle();
    profilesRobot.expectIdentityIsDefault('Default Identity 1', imagePaths);

    await profilesRobot.selectIdentityAsDefault(
      'Default Identity 2',
      imagePaths,
    );
    await $.pumpAndTrySettle();
    profilesRobot.expectIdentityIsDefault('Default Identity 2', imagePaths);
  }
}
