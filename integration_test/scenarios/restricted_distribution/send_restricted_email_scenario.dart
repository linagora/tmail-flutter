import '../../base/base_test_scenario.dart';
import 'restricted_distribution_composer_mixin.dart';

/// The option turned on shows the lock chip and sends the message with the dr keyword and header.
class SendRestrictedEmailScenario extends BaseTestScenario with RestrictedDistributionComposerMixin {
  const SendRestrictedEmailScenario(super.$, super.robots);

  static const _subject = 'Restricted budget review';

  @override
  Future<void> prepare() async {
    await super.prepare();
    await enableRestrictedDistribution();
  }

  @override
  Future<void> runTestLogic() async {
    await openComposerTo(_subject);
    await robots.composerRobot().addContent('Figures for the board only.');

    await toggleRestrictedDistribution();
    await robots.composerRobot().restrictedDistribution.expectChipVisible();

    await send();
    await expectSentCopyRestricted(_subject, isRestricted: true);
  }
}
