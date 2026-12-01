import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/rename_personal_folder_with_enter_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should rename personal folder when Enter is pressed in the rename dialog',
    scenarioBuilder: ($, robots) => RenamePersonalFolderWithEnterScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
