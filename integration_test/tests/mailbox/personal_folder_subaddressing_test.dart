import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/personal_folder_subaddressing_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should allow subaddressing on a personal folder with a space and accents and copy its encoded subaddress',
    scenarioBuilder: ($, robots) => PersonalFolderSubaddressingScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
