import '../../base/test_base.dart';
import '../../models/test_tags.dart';
import '../../scenarios/mailbox/keep_renamed_folder_on_counts_refresh_scenario.dart';

void main() {
  TestBase().runPatrolTest(
    description: 'Should keep the new name of a folder renamed by another client '
        'when only its unread count changes afterwards',
    scenarioBuilder: ($, robots) => KeepRenamedFolderOnCountsRefreshScenario($, robots),
    tags: [TestTags.android, TestTags.ios, TestTags.web],
  );
}
