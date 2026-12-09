import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/team_folder_subaddressing_as_member_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should hide subaddressing actions on a team folder when the user is only a member',
    scenarioBuilder: ($, robots) => TeamFolderSubaddressingAsMemberScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
