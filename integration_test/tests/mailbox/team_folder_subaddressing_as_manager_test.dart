import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/team_folder_subaddressing_as_manager_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should let a team mailbox manager allow subaddressing on a team folder and copy its subaddress',
    scenarioBuilder: ($, robots) => TeamFolderSubaddressingAsManagerScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
