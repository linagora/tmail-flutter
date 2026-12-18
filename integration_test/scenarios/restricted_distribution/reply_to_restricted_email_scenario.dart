import '../../base/base_test_scenario.dart';
import 'restricted_distribution_composer_mixin.dart';

/// A reply to a restricted email cannot be made ordinary and is sent with the dr keyword and header.
class ReplyToRestrictedEmailScenario extends BaseTestScenario with RestrictedDistributionComposerMixin {
  const ReplyToRestrictedEmailScenario(super.$, super.robots);

  static const _subject = 'Answer within the company';

  @override
  Future<void> prepare() async {
    await super.prepare();
    await enableRestrictedDistribution();
  }

  @override
  Future<void> runTestLogic() async {
    await openReplyToRestrictedEmail(_subject);

    final restrictedDistribution = robots.composerRobot().restrictedDistribution;
    await restrictedDistribution.expectRestrictionRequired();
    await restrictedDistribution.expectOptionLocked();

    await send();
    await expectSentCopyRestricted('Re: $_subject', isRestricted: true);
  }
}
