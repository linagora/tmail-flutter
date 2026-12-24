import '../../base/base_test_scenario.dart';
import 'restricted_distribution_composer_mixin.dart';

/// The option turned on then off sends the message untouched.
class SendEmailWithRestrictionTurnedOffScenario extends BaseTestScenario
    with RestrictedDistributionComposerMixin {
  const SendEmailWithRestrictionTurnedOffScenario(super.$, super.robots);

  static const _subject = 'Open agenda for the offsite';

  @override
  Future<void> prepare() async {
    await super.prepare();
    await enableRestrictedDistribution();
  }

  @override
  Future<void> runTestLogic() async {
    await openComposerTo(_subject);
    await robots.composerRobot().addContent('Everyone is welcome to add items.');

    await toggleRestrictedDistribution();
    await robots.composerRobot().restrictedDistribution.expectChipVisible();
    await toggleRestrictedDistribution();
    await robots.composerRobot().restrictedDistribution.expectChipHidden();

    await send();
    await expectSentCopyRestricted(_subject, isRestricted: false);
  }
}
