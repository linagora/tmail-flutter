import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/composer/send_from_team_mailbox_identity_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should set the signed-in user as Sender when sending from a team mailbox identity, unless sent anonymously',
    scenarioBuilder: ($, robots) => SendFromTeamMailboxIdentityScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
